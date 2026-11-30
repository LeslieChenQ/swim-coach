import {
  Injectable,
  BadRequestException,
  NotFoundException,
  Controller,
  Get,
  Post,
  Patch,
  Param,
  Body,
  Query,
  Module,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.module';
import { NotificationsService } from '../notifications/notifications.module';
import { CurrentUser, JwtUserPayload, Roles } from '../../common/auth.common';

@Injectable()
export class PackagesService {
  constructor(
    private prisma: PrismaService,
    private notifications: NotificationsService,
  ) {}

  async listTemplates(includeInactive = false) {
    return this.prisma.courseTemplate.findMany({
      where: includeInactive ? {} : { isActive: true },
      orderBy: { createdAt: 'asc' },
    });
  }

  async upsertTemplate(body: {
    id?: string;
    name: string;
    classType: 'ONE_ON_ONE' | 'SMALL_GROUP' | 'LONG_TERM';
    totalLessons: number;
    referencePrice: number;
    maxStudents?: number;
    validityDays?: number;
    defaultCoachFee: number;
    description?: string;
    isActive?: boolean;
  }) {
    if (!body.name?.trim()) throw new BadRequestException('课包名称不能为空');
    const payload = {
      name: body.name.trim(),
      classType: body.classType,
      totalLessons: Number(body.totalLessons),
      referencePrice: Number(body.referencePrice),
      maxStudents: Number(body.maxStudents || (body.classType === 'ONE_ON_ONE' ? 1 : 6)),
      validityDays: Number(body.validityDays || 180),
      defaultCoachFee: Number(body.defaultCoachFee || 100),
      description: body.description,
      ...(body.isActive !== undefined ? { isActive: Boolean(body.isActive) } : {}),
    };
    if (body.id) {
      return this.prisma.courseTemplate.update({ where: { id: body.id }, data: payload });
    }
    return this.prisma.courseTemplate.create({ data: payload });
  }

  async enrollPackage(
    user: JwtUserPayload,
    body: {
      studentId: string;
      templateId: string;
      venueId?: string;
      primaryCoachId?: string;
      totalLessons?: number;
      paidAmount: number;
      paymentNote?: string;
    },
  ) {
    const [student, template] = await Promise.all([
      this.prisma.student.findUnique({ where: { id: body.studentId } }),
      this.prisma.courseTemplate.findUnique({ where: { id: body.templateId } }),
    ]);
    if (!student) throw new NotFoundException('学员档案不存在');
    if (!template) throw new NotFoundException('课包模板不存在');

    const isManager = user.roles.includes('MANAGER');
    const totalLessons = Number(body.totalLessons || template.totalLessons);
    const paidAmount = Number(body.paidAmount ?? template.referencePrice);
    const now = new Date();
    const expiresAt = new Date(now.getTime() + template.validityDays * 24 * 3600 * 1000);
    const primaryCoachId = body.primaryCoachId || (user.roles.includes('COACH') ? user.userId : null);

    const pkg = await this.prisma.enrollmentPackage.create({
      data: {
        studentId: student.id,
        templateId: template.id,
        classType: template.classType,
        venueId: body.venueId || null,
        primaryCoachId,
        totalLessons,
        paidAmount,
        paymentNote: body.paymentNote,
        approvalStatus: isManager ? 'APPROVED' : 'PENDING_APPROVAL',
        status: 'ACTIVE',
        createdById: user.userId,
        approvedById: isManager ? user.userId : null,
        approvedAt: isManager ? now : null,
        expiresAt,
        auditLogs: {
          create: {
            action: isManager ? 'APPROVE_OPEN' : 'CREATE_APPLY',
            deltaLessons: totalLessons,
            amountDelta: paidAmount,
            operatorId: user.userId,
            remark: isManager
              ? `馆长直接开通「${template.name}」${totalLessons}节`
              : `教练 ${user.name} 提交录课申请，待馆长审批`,
          },
        },
      },
      include: { student: true, template: true, primaryCoach: { select: { id: true, name: true } }, venue: true },
    });

    if (!isManager) {
      await this.notifications.notifyManagers({
        type: 'PACKAGE_APPROVAL',
        title: `新录课待审批：${student.name}`,
        content: `${user.name} 申请为学员 ${student.name} 开通「${template.name}」(${totalLessons}节)，实收 ¥${paidAmount}。`,
        relatedType: 'PACKAGE_APPROVAL',
        relatedId: pkg.id,
      });
    } else if (student.guardianId) {
      await this.notifications.notifyUser({
        userId: student.guardianId,
        type: 'PACKAGE_APPROVAL',
        title: `课包开通成功：${student.name}`,
        content: `已为 ${student.name} 成功开通「${template.name}」共 ${totalLessons} 课时。`,
        relatedType: 'PACKAGE',
        relatedId: pkg.id,
      });
    }

    return pkg;
  }

  async approvePackage(manager: JwtUserPayload, id: string) {
    const pkg = await this.prisma.enrollmentPackage.findUnique({
      where: { id },
      include: { student: true, template: true },
    });
    if (!pkg) throw new NotFoundException('课包记录不存在');
    if (pkg.approvalStatus !== 'PENDING_APPROVAL') {
      throw new BadRequestException('该课包不在待审批状态');
    }

    const updated = await this.prisma.enrollmentPackage.update({
      where: { id },
      data: {
        approvalStatus: 'APPROVED',
        approvedById: manager.userId,
        approvedAt: new Date(),
        auditLogs: {
          create: {
            action: 'APPROVE_OPEN',
            deltaLessons: 0,
            amountDelta: 0,
            operatorId: manager.userId,
            remark: `馆长 ${manager.name} 审批通过课包开通申请`,
          },
        },
      },
      include: { student: true, template: true, primaryCoach: { select: { id: true, name: true } } },
    });

    await this.notifications.notifyUser({
      userId: pkg.createdById,
      type: 'PACKAGE_APPROVAL',
      title: `录课审批通过：${pkg.student.name}`,
      content: `您为 ${pkg.student.name} 提交的「${pkg.template.name}」已由馆长审批生效。`,
      relatedType: 'PACKAGE',
      relatedId: pkg.id,
    });
    if (pkg.student.guardianId) {
      await this.notifications.notifyUser({
        userId: pkg.student.guardianId,
        type: 'PACKAGE_APPROVAL',
        title: `新课包已生效：${pkg.student.name}`,
        content: `${pkg.student.name} 的「${pkg.template.name}」(${pkg.totalLessons}节) 已审核生效，现在可以查看或预约课程。`,
        relatedType: 'PACKAGE',
        relatedId: pkg.id,
      });
    }

    return updated;
  }

  async rejectPackage(manager: JwtUserPayload, id: string, reason?: string) {
    const pkg = await this.prisma.enrollmentPackage.findUnique({
      where: { id },
      include: { student: true, template: true },
    });
    if (!pkg) throw new NotFoundException('课包不存在');
    const updated = await this.prisma.enrollmentPackage.update({
      where: { id },
      data: {
        approvalStatus: 'REJECTED',
        status: 'DISABLED',
        rejectReason: reason || '财务核对未通过',
        auditLogs: {
          create: {
            action: 'REJECT_OPEN',
            operatorId: manager.userId,
            remark: `馆长驳回申请：${reason || '信息有误'}`,
          },
        },
      },
    });
    await this.notifications.notifyUser({
      userId: pkg.createdById,
      type: 'PACKAGE_APPROVAL',
      title: `录课申请被驳回：${pkg.student.name}`,
      content: `驳回原因：${reason || '请核对收款信息后重新提交'}`,
      relatedType: 'PACKAGE',
      relatedId: pkg.id,
    });
    return updated;
  }

  async adjustLessons(
    manager: JwtUserPayload,
    id: string,
    body: { deltaLessons: number; amountDelta?: number; remark: string },
  ) {
    const pkg = await this.prisma.enrollmentPackage.findUnique({ where: { id } });
    if (!pkg) throw new NotFoundException('课包不存在');
    const delta = Number(body.deltaLessons);
    if (!delta) throw new BadRequestException('变动课时不能为 0');
    const newTotal = pkg.totalLessons + delta;
    if (newTotal < pkg.consumedLessons + pkg.pendingConfirmLessons) {
      throw new BadRequestException('扣减后总课时不能小于已消课与待确认课时之和');
    }

    return this.prisma.enrollmentPackage.update({
      where: { id },
      data: {
        totalLessons: newTotal,
        paidAmount: pkg.paidAmount + Number(body.amountDelta || 0),
        lowBalanceAlerted: false,
        status: newTotal > pkg.consumedLessons ? 'ACTIVE' : 'COMPLETED',
        auditLogs: {
          create: {
            action: 'MANUAL_ADJUST',
            deltaLessons: delta,
            amountDelta: Number(body.amountDelta || 0),
            operatorId: manager.userId,
            remark: body.remark || '馆长手动调整课时',
          },
        },
      },
      include: { student: true, template: true },
    });
  }

  async assignCoach(
    manager: JwtUserPayload,
    id: string,
    body: { primaryCoachId?: string; substituteCoachId?: string | null },
  ) {
    return this.prisma.enrollmentPackage.update({
      where: { id },
      data: {
        ...(body.primaryCoachId !== undefined ? { primaryCoachId: body.primaryCoachId } : {}),
        ...(body.substituteCoachId !== undefined ? { substituteCoachId: body.substituteCoachId || null } : {}),
        auditLogs: {
          create: {
            action: 'MANUAL_ADJUST',
            operatorId: manager.userId,
            remark: '馆长更新绑定主教练/临时授权代课教练',
          },
        },
      },
      include: { primaryCoach: { select: { id: true, name: true } }, substituteCoach: { select: { id: true, name: true } } },
    });
  }

  async listPackages(user: JwtUserPayload, query: { approvalStatus?: string; studentId?: string }) {
    const isManager = user.roles.includes('MANAGER');
    const isCoach = user.roles.includes('COACH');
    const where: any = {};
    if (query.approvalStatus) where.approvalStatus = query.approvalStatus;
    if (query.studentId) where.studentId = query.studentId;

    if (!isManager) {
      if (isCoach) {
        where.OR = [
          { primaryCoachId: user.userId },
          { substituteCoachId: user.userId },
          { createdById: user.userId },
        ];
      } else {
        where.student = { OR: [{ guardianId: user.userId }, { guardianPhone: user.phone }] };
      }
    }

    return this.prisma.enrollmentPackage.findMany({
      where,
      include: {
        student: true,
        template: true,
        venue: true,
        primaryCoach: { select: { id: true, name: true, phone: true } },
        substituteCoach: { select: { id: true, name: true, phone: true } },
        createdBy: { select: { id: true, name: true } },
        auditLogs: {
          include: { operator: { select: { id: true, name: true } } },
          orderBy: { createdAt: 'desc' },
          take: 15,
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async checkAndAlertLowBalance(packageId: string) {
    const [pkg, setting] = await Promise.all([
      this.prisma.enrollmentPackage.findUnique({
        where: { id: packageId },
        include: { student: true, template: true },
      }),
      this.prisma.clubSetting.findUnique({ where: { id: 'default' } }),
    ]);
    if (!pkg || pkg.approvalStatus !== 'APPROVED') return;
    const threshold = setting?.lowBalanceThreshold ?? 3;
    const remaining = pkg.totalLessons - pkg.consumedLessons - pkg.pendingConfirmLessons;

    if (remaining <= 0 && pkg.pendingConfirmLessons === 0 && pkg.status === 'ACTIVE') {
      await this.prisma.enrollmentPackage.update({ where: { id: pkg.id }, data: { status: 'COMPLETED' } });
    }

    if (remaining <= threshold && remaining >= 0 && !pkg.lowBalanceAlerted) {
      await this.prisma.enrollmentPackage.update({ where: { id: pkg.id }, data: { lowBalanceAlerted: true } });
      if (pkg.student.guardianId) {
        await this.notifications.notifyUser({
          userId: pkg.student.guardianId,
          type: 'LOW_BALANCE',
          title: `课时余量提醒：${pkg.student.name} 剩余 ${remaining} 节`,
          content: `「${pkg.template.name}」剩余可用课时为 ${remaining} 节，如需保留习惯时段可联系教练或前台续费。`,
          relatedType: 'PACKAGE',
          relatedId: pkg.id,
        });
      }
      if (pkg.primaryCoachId) {
        await this.notifications.notifyUser({
          userId: pkg.primaryCoachId,
          type: 'LOW_BALANCE',
          title: `学员续费预警：${pkg.student.name} 仅剩 ${remaining} 节`,
          content: `学员 ${pkg.student.name} 的「${pkg.template.name}」剩余 ${remaining} 节，请及时跟进教学总结与续课沟通。`,
          relatedType: 'PACKAGE',
          relatedId: pkg.id,
        });
      }
    }
  }
}

@Controller('packages')
export class PackagesController {
  constructor(private service: PackagesService) {}

  @Get('templates')
  listTemplates() {
    return this.service.listTemplates(true);
  }

  @Roles('MANAGER')
  @Post('templates')
  upsertTemplate(@Body() body: any) {
    return this.service.upsertTemplate(body);
  }

  @Get()
  list(@CurrentUser() user: JwtUserPayload, @Query() query: any) {
    return this.service.listPackages(user, query);
  }

  @Roles('MANAGER', 'COACH')
  @Post('enroll')
  enroll(@CurrentUser() user: JwtUserPayload, @Body() body: any) {
    return this.service.enrollPackage(user, body);
  }

  @Roles('MANAGER')
  @Post(':id/approve')
  approve(@CurrentUser() user: JwtUserPayload, @Param('id') id: string) {
    return this.service.approvePackage(user, id);
  }

  @Roles('MANAGER')
  @Post(':id/reject')
  reject(@CurrentUser() user: JwtUserPayload, @Param('id') id: string, @Body('reason') reason?: string) {
    return this.service.rejectPackage(user, id, reason);
  }

  @Roles('MANAGER')
  @Patch(':id/adjust')
  adjust(@CurrentUser() user: JwtUserPayload, @Param('id') id: string, @Body() body: any) {
    return this.service.adjustLessons(user, id, body);
  }

  @Roles('MANAGER')
  @Patch(':id/assign-coach')
  assignCoach(@CurrentUser() user: JwtUserPayload, @Param('id') id: string, @Body() body: any) {
    return this.service.assignCoach(user, id, body);
  }
}

@Module({
  controllers: [PackagesController],
  providers: [PackagesService],
  exports: [PackagesService],
})
export class PackagesModule {}
