import {
  Injectable,
  Logger,
  BadRequestException,
  NotFoundException,
  ForbiddenException,
  Controller,
  Get,
  Post,
  Param,
  Body,
  Query,
  Module,
} from '@nestjs/common';
import { Cron } from '@nestjs/schedule';
import { PrismaService } from '../../prisma/prisma.module';
import { NotificationsService } from '../notifications/notifications.module';
import { PackagesModule, PackagesService } from '../packages/packages.module';
import { CurrentUser, JwtUserPayload, Roles } from '../../common/auth.common';

@Injectable()
export class AttendanceService {
  private readonly logger = new Logger(AttendanceService.name);

  constructor(
    private prisma: PrismaService,
    private notifications: NotificationsService,
    private packagesService: PackagesService,
  ) {}

  async requestLeaveOrCancel(user: JwtUserPayload, attendanceId: string, reason?: string) {
    const att = await this.prisma.attendanceRecord.findUnique({
      where: { id: attendanceId },
      include: {
        student: true,
        session: { include: { venue: true } },
      },
    });
    if (!att) throw new NotFoundException('约课记录不存在');
    if (att.session.status !== 'SCHEDULED') {
      throw new BadRequestException('该课程已结束或已取消，无法操作请假');
    }

    const isStaff = user.roles.includes('MANAGER') || user.roles.includes('COACH');
    if (!isStaff && att.student.guardianId !== user.userId && att.student.guardianPhone !== user.phone) {
      throw new ForbiddenException('无权操作他人课表');
    }

    const setting = await this.prisma.clubSetting.findUnique({ where: { id: 'default' } });
    const freeCancelHours = setting?.freeCancelHours ?? 6;
    const hoursBeforeStart = (att.session.startTime.getTime() - Date.now()) / (3600 * 1000);

    // 1. 距开课 >= N 小时（或教练/馆长主动代为免扣取消）：直接免审批通过
    if (hoursBeforeStart >= freeCancelHours || isStaff) {
      await this.prisma.$transaction(async (tx) => {
        const is1v1 = att.session.classType === 'ONE_ON_ONE';
        await tx.attendanceRecord.update({
          where: { id: att.id },
          data: {
            attendanceStatus: is1v1 ? 'CANCELLED_FREE' : 'LEAVE_APPROVED',
            leaveReason: reason || '提前免费取消/请假',
            leaveRequestedAt: new Date(),
          },
        });
        if (is1v1) {
          await tx.lessonSession.update({ where: { id: att.sessionId }, data: { status: 'CANCELLED' } });
          if (att.session.slotId) {
            await tx.coachSlot.update({ where: { id: att.session.slotId }, data: { status: 'OPEN' } });
          }
        }
      });

      await this.notifications.notifyUser({
        userId: att.session.coachId,
        type: 'LEAVE',
        title: `取消/请假通知：${att.student.name}`,
        content: `${att.student.name} 已提前请假取消「${att.session.title}」（免扣课时${att.session.classType === 'ONE_ON_ONE' ? '，原时段已重新开放' : ''}）。原因：${reason || '时间调整'}`,
        relatedType: 'SESSION',
        relatedId: att.sessionId,
      });

      return { mode: 'FREE_APPROVED', message: '已成功取消/请假，本次不扣减课时' };
    }

    // 2. 临开课不足 N 小时：进入待教练/馆长审批
    await this.prisma.attendanceRecord.update({
      where: { id: att.id },
      data: {
        attendanceStatus: 'LEAVE_PENDING',
        leaveReason: reason || '临时突发情况申请请假',
        leaveRequestedAt: new Date(),
      },
    });

    await this.notifications.notifyUser({
      userId: att.session.coachId,
      type: 'LEAVE',
      title: `紧急请假待审批：${att.student.name}`,
      content: `距开课不足 ${freeCancelHours} 小时，${att.student.name} 申请临时请假（原因：${reason || '未填写'}），请尽快审批。`,
      relatedType: 'ATTENDANCE',
      relatedId: att.id,
    });

    return {
      mode: 'PENDING_REVIEW',
      message: `距离开课不足 ${freeCancelHours} 小时，已提交临时请假申请，等待教练或馆长审批`,
    };
  }

  async reviewLeave(
    reviewer: JwtUserPayload,
    attendanceId: string,
    body: { approve: boolean; note?: string },
  ) {
    const att = await this.prisma.attendanceRecord.findUnique({
      where: { id: attendanceId },
      include: { student: true, session: true },
    });
    if (!att) throw new NotFoundException('记录不存在');
    if (att.attendanceStatus !== 'LEAVE_PENDING') {
      throw new BadRequestException('该记录不在待审批请假状态');
    }

    if (body.approve) {
      await this.prisma.$transaction(async (tx) => {
        await tx.attendanceRecord.update({
          where: { id: att.id },
          data: {
            attendanceStatus: 'LEAVE_APPROVED',
            leaveReviewedById: reviewer.userId,
            leaveReviewNote: body.note || '准假免扣课时',
          },
        });
        if (att.session.classType === 'ONE_ON_ONE') {
          await tx.lessonSession.update({ where: { id: att.sessionId }, data: { status: 'CANCELLED' } });
          if (att.session.slotId && att.session.startTime > new Date()) {
            await tx.coachSlot.update({ where: { id: att.session.slotId }, data: { status: 'OPEN' } });
          }
        }
      });
    } else {
      await this.prisma.attendanceRecord.update({
        where: { id: att.id },
        data: {
          attendanceStatus: 'BOOKED',
          leaveReviewedById: reviewer.userId,
          leaveReviewNote: body.note || '临近开课泳道已预留，未批准免扣请假',
        },
      });
    }

    if (att.student.guardianId) {
      await this.notifications.notifyUser({
        userId: att.student.guardianId,
        type: 'LEAVE',
        title: body.approve ? `请假已批准：${att.student.name}` : `请假申请未通过：${att.student.name}`,
        content: body.approve
          ? `${reviewer.name} 已批准 ${att.student.name} 的请假申请，本次不扣减课时。`
          : `${reviewer.name} 驳回了临时请假申请（说明：${body.note || '请按时出勤或课后协商'}）。`,
        relatedType: 'ATTENDANCE',
        relatedId: att.id,
      });
    }
    return { success: true };
  }

  private async resolveCoachFee(coachId: string, templateId: string, defaultFee: number): Promise<number> {
    const override = await this.prisma.coachFeeOverride.findUnique({
      where: { coachId_templateId: { coachId, templateId } },
    });
    return override ? override.feePerLesson : defaultFee;
  }

  async submitSessionRollcall(
    staff: JwtUserPayload,
    sessionId: string,
    body: {
      batchDistanceMeters?: number;
      commonSummary?: string;
      records: Array<{
        attendanceId: string;
        attendanceStatus: 'PRESENT' | 'ABSENT_DEDUCT' | 'ABSENT_WAIVED' | 'LEAVE_APPROVED';
        distanceMeters?: number;
        coachComment?: string;
        skillUpdates?: Array<{ skillNodeId: string; status: 'NOT_STARTED' | 'PRACTICING' | 'MASTERED' }>;
        timings?: Array<{
          stroke: 'FREESTYLE' | 'BREASTSTROKE' | 'BACKSTROKE' | 'BUTTERFLY' | 'MEDLEY';
          distanceMeters: number;
          durationSeconds: number;
          note?: string;
        }>;
      }>;
    },
  ) {
    const session = await this.prisma.lessonSession.findUnique({
      where: { id: sessionId },
      include: {
        attendances: { include: { student: true, package: { include: { template: true } } } },
      },
    });
    if (!session) throw new NotFoundException('课次不存在');
    if (!staff.roles.includes('MANAGER') && session.coachId !== staff.userId) {
      throw new ForbiddenException('仅本节课授课教练或馆长可提交点名消课');
    }
    if (session.rollcallAt) {
      throw new BadRequestException('本节课已完成点名，如需调整请联系馆长在消课管理中操作');
    }

    const setting = await this.prisma.clubSetting.findUnique({ where: { id: 'default' } });
    const autoConfirmHours = setting?.autoConfirmHours ?? 24;
    const now = new Date();
    const deadline = new Date(now.getTime() + autoConfirmHours * 3600 * 1000);
    const batchDist = Number(body.batchDistanceMeters || 0);

    // 预取技能节点名称以便生成快照
    const allSkillNodes = await this.prisma.skillNode.findMany();
    const skillNameMap = new Map(allSkillNodes.map((n) => [n.id, n.name]));

    const pendingNotifyPayloads: Array<{ guardianId: string; studentName: string; attId: string; dist: number; comment?: string }> = [];

    await this.prisma.$transaction(async (tx) => {
      await tx.lessonSession.update({
        where: { id: session.id },
        data: {
          status: 'COMPLETED',
          batchDistanceMeters: batchDist,
          commonSummary: body.commonSummary,
          rollcallAt: now,
        },
      });

      for (const item of body.records) {
        const att = session.attendances.find((a) => a.id === item.attendanceId);
        if (!att) continue;

        const shouldDeduct = item.attendanceStatus === 'PRESENT' || item.attendanceStatus === 'ABSENT_DEDUCT';
        const fee = shouldDeduct
          ? await this.resolveCoachFee(session.coachId, att.package.templateId, att.package.template.defaultCoachFee)
          : 0;
        const dist = item.attendanceStatus === 'PRESENT' ? Number(item.distanceMeters ?? batchDist) : 0;

        // 更新技能树三态进度
        const updatedSnapshots: Array<{ nodeName: string; status: string }> = [];
        if (Array.isArray(item.skillUpdates)) {
          for (const su of item.skillUpdates) {
            await tx.studentSkillProgress.upsert({
              where: { studentId_skillNodeId: { studentId: att.studentId, skillNodeId: su.skillNodeId } },
              create: {
                studentId: att.studentId,
                skillNodeId: su.skillNodeId,
                status: su.status,
                updatedById: staff.userId,
              },
              update: {
                status: su.status,
                updatedById: staff.userId,
              },
            });
            const nodeName = skillNameMap.get(su.skillNodeId);
            if (nodeName) updatedSnapshots.push({ nodeName, status: su.status });
          }
        }

        // 更新出勤与待确认消课状态
        await tx.attendanceRecord.update({
          where: { id: att.id },
          data: {
            attendanceStatus: item.attendanceStatus,
            deductStatus: shouldDeduct ? 'PENDING_CONFIRM' : 'NONE',
            deductLessons: shouldDeduct ? 1 : 0,
            autoConfirmDeadline: shouldDeduct ? deadline : null,
            coachFeeEarned: fee,
            distanceMeters: dist,
            coachComment: item.coachComment || body.commonSummary,
            skillUpdatesJson: updatedSnapshots.length > 0 ? JSON.stringify(updatedSnapshots) : null,
          },
        });

        // 写入分段秒表测验记录
        if (Array.isArray(item.timings)) {
          for (const tm of item.timings) {
            if (tm.durationSeconds > 0 && tm.distanceMeters > 0) {
              await tx.swimTimingLog.create({
                data: {
                  studentId: att.studentId,
                  attendanceId: att.id,
                  stroke: tm.stroke,
                  distanceMeters: Number(tm.distanceMeters),
                  durationSeconds: Number(tm.durationSeconds),
                  recordedById: staff.userId,
                  note: tm.note,
                },
              });
            }
          }
        }

        if (shouldDeduct) {
          await tx.enrollmentPackage.update({
            where: { id: att.packageId },
            data: { pendingConfirmLessons: { increment: 1 } },
          });
          if (att.student.guardianId) {
            pendingNotifyPayloads.push({
              guardianId: att.student.guardianId,
              studentName: att.student.name,
              attId: att.id,
              dist,
              comment: item.coachComment || body.commonSummary,
            });
          }
        }
      }
    });

    for (const p of pendingNotifyPayloads) {
      await this.notifications.notifyUser({
        userId: p.guardianId,
        type: 'CONFIRM_DEDUCT',
        title: `消课待确认：${p.studentName}（${session.title}）`,
        content: `本节游程 ${p.dist} 米。评语：${p.comment || '课堂表现棒！'}。请点击确认消课，${autoConfirmHours} 小时内未异议将自动确认。`,
        relatedType: 'ATTENDANCE',
        relatedId: p.attId,
      });
    }

    return { message: '课堂点名与训练成长档案提交成功', pendingConfirmCount: pendingNotifyPayloads.length };
  }

  private async finalizeConfirmDeduction(attId: string, method: 'PARENT_MANUAL' | 'AUTO_TIMEOUT' | 'MANAGER_RESOLVE', operatorId: string) {
    const att = await this.prisma.attendanceRecord.findUnique({
      where: { id: attId },
      include: { session: true, student: true },
    });
    if (!att || (att.deductStatus !== 'PENDING_CONFIRM' && att.deductStatus !== 'DISPUTED')) {
      return null;
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.attendanceRecord.update({
        where: { id: att.id },
        data: {
          deductStatus: 'CONFIRMED',
          confirmedAt: new Date(),
          confirmMethod: method,
        },
      });
      await tx.enrollmentPackage.update({
        where: { id: att.packageId },
        data: {
          pendingConfirmLessons: { decrement: 1 },
          consumedLessons: { increment: att.deductLessons },
        },
      });
      await tx.packageAuditLog.create({
        data: {
          packageId: att.packageId,
          action: 'CONSUME_DEDUCT',
          deltaLessons: -att.deductLessons,
          operatorId,
          remark: `${att.session.title} 消课确认（${method === 'AUTO_TIMEOUT' ? '超24小时自动确认' : method === 'PARENT_MANUAL' ? '家长手动确认' : '馆长核实确认'}）`,
        },
      });
    });

    await this.packagesService.checkAndAlertLowBalance(att.packageId);
    return att;
  }

  async parentConfirm(user: JwtUserPayload, attendanceId: string) {
    const att = await this.prisma.attendanceRecord.findUnique({
      where: { id: attendanceId },
      include: { student: true },
    });
    if (!att) throw new NotFoundException('记录不存在');
    if (att.student.guardianId !== user.userId && att.student.guardianPhone !== user.phone) {
      throw new ForbiddenException('无权确认该消课单');
    }
    if (att.deductStatus !== 'PENDING_CONFIRM') {
      throw new BadRequestException('该消课单已确认或处理完毕');
    }
    await this.finalizeConfirmDeduction(attendanceId, 'PARENT_MANUAL', user.userId);
    return { message: '已确认消课，感谢您的配合！' };
  }

  async parentDispute(user: JwtUserPayload, attendanceId: string, reason: string) {
    const att = await this.prisma.attendanceRecord.findUnique({
      where: { id: attendanceId },
      include: { student: true, session: true },
    });
    if (!att) throw new NotFoundException('记录不存在');
    if (att.student.guardianId !== user.userId && att.student.guardianPhone !== user.phone) {
      throw new ForbiddenException('无权操作');
    }
    if (att.deductStatus !== 'PENDING_CONFIRM') {
      throw new BadRequestException('仅待确认状态的记录可发起异议');
    }
    await this.prisma.attendanceRecord.update({
      where: { id: attendanceId },
      data: {
        deductStatus: 'DISPUTED',
        disputeReason: reason || '家长对出勤扣课存在疑问',
      },
    });
    await this.notifications.notifyManagers({
      type: 'CONFIRM_DEDUCT',
      title: `消课异议待处理：${att.student.name}`,
      content: `家长对「${att.session.title}」发起消课异议：${reason || '请核实考勤'}`,
      relatedType: 'ATTENDANCE',
      relatedId: att.id,
    });
    return { message: '已提交消课异议，暂停自动扣课，馆长核实后将为您处理' };
  }

  async managerResolveDispute(
    manager: JwtUserPayload,
    attendanceId: string,
    body: { sustainDeduct: boolean; note?: string },
  ) {
    const att = await this.prisma.attendanceRecord.findUnique({
      where: { id: attendanceId },
      include: { student: true, session: true },
    });
    if (!att) throw new NotFoundException('记录不存在');

    if (body.sustainDeduct) {
      await this.prisma.attendanceRecord.update({
        where: { id: attendanceId },
        data: { managerResolveNote: body.note || '馆长核实维持扣课' },
      });
      await this.finalizeConfirmDeduction(attendanceId, 'MANAGER_RESOLVE', manager.userId);
    } else {
      await this.prisma.$transaction(async (tx) => {
        const wasConfirmed = att.deductStatus === 'CONFIRMED';
        await tx.attendanceRecord.update({
          where: { id: attendanceId },
          data: {
            deductStatus: 'REVERSED',
            coachFeeEarned: 0,
            managerResolveNote: body.note || '馆长冲正退回课时',
          },
        });
        await tx.enrollmentPackage.update({
          where: { id: att.packageId },
          data: wasConfirmed
            ? { consumedLessons: { decrement: att.deductLessons }, status: 'ACTIVE' }
            : { pendingConfirmLessons: { decrement: 1 } },
        });
        await tx.packageAuditLog.create({
          data: {
            packageId: att.packageId,
            action: 'REVERSE_REFUND',
            deltaLessons: att.deductLessons,
            operatorId: manager.userId,
            remark: `馆长冲正退回「${att.session.title}」课时：${body.note || '免扣退回'}`,
          },
        });
      });
    }

    if (att.student.guardianId) {
      await this.notifications.notifyUser({
        userId: att.student.guardianId,
        type: 'CONFIRM_DEDUCT',
        title: `消课异议处理结果：${att.student.name}`,
        content: body.sustainDeduct
          ? `经馆长核实维持本次消课扣减（说明：${body.note || '考勤核对无误'}）。`
          : `馆长已为您冲正退回本次课时（说明：${body.note || '已返还1课时至课包'}）。`,
        relatedType: 'ATTENDANCE',
        relatedId: att.id,
      });
    }
    return { success: true };
  }

  @Cron('*/5 * * * *')
  async handleAutoConfirmTimeout() {
    const expired = await this.prisma.attendanceRecord.findMany({
      where: {
        deductStatus: 'PENDING_CONFIRM',
        autoConfirmDeadline: { lte: new Date() },
      },
      include: { session: true },
    });
    if (expired.length === 0) return { processed: 0 };

    for (const item of expired) {
      await this.finalizeConfirmDeduction(item.id, 'AUTO_TIMEOUT', item.session.coachId);
    }
    this.logger.log(`⏰ 自动确认消课定时任务完成，共结算 ${expired.length} 笔超时待确认消课`);
    return { processed: expired.length };
  }

  async listAttendances(user: JwtUserPayload, query: { deductStatus?: string; studentId?: string; leavePendingOnly?: string }) {
    const where: any = {};
    if (query.deductStatus) where.deductStatus = query.deductStatus;
    if (query.studentId) where.studentId = query.studentId;
    if (query.leavePendingOnly === 'true') where.attendanceStatus = 'LEAVE_PENDING';

    const isManager = user.roles.includes('MANAGER');
    const isCoach = user.roles.includes('COACH');
    if (!isManager) {
      if (isCoach) {
        where.session = { coachId: user.userId };
      } else {
        where.student = { OR: [{ guardianId: user.userId }, { guardianPhone: user.phone }] };
      }
    }

    return this.prisma.attendanceRecord.findMany({
      where,
      include: {
        student: true,
        session: { include: { venue: true, coach: { select: { id: true, name: true } } } },
        package: { include: { template: true } },
        timings: true,
      },
      orderBy: { updatedAt: 'desc' },
      take: 80,
    });
  }
}

@Controller('attendance')
export class AttendanceController {
  constructor(private service: AttendanceService) {}

  @Get()
  list(@CurrentUser() user: JwtUserPayload, @Query() query: any) {
    return this.service.listAttendances(user, query);
  }

  @Post(':id/leave')
  requestLeave(@CurrentUser() user: JwtUserPayload, @Param('id') id: string, @Body('reason') reason?: string) {
    return this.service.requestLeaveOrCancel(user, id, reason);
  }

  @Roles('MANAGER', 'COACH')
  @Post(':id/review-leave')
  reviewLeave(@CurrentUser() user: JwtUserPayload, @Param('id') id: string, @Body() body: any) {
    return this.service.reviewLeave(user, id, body);
  }

  @Roles('MANAGER', 'COACH')
  @Post('session/:sessionId/rollcall')
  rollcall(@CurrentUser() user: JwtUserPayload, @Param('sessionId') sessionId: string, @Body() body: any) {
    return this.service.submitSessionRollcall(user, sessionId, body);
  }

  @Post(':id/confirm')
  confirm(@CurrentUser() user: JwtUserPayload, @Param('id') id: string) {
    return this.service.parentConfirm(user, id);
  }

  @Post(':id/dispute')
  dispute(@CurrentUser() user: JwtUserPayload, @Param('id') id: string, @Body('reason') reason: string) {
    return this.service.parentDispute(user, id, reason);
  }

  @Roles('MANAGER')
  @Post(':id/resolve')
  resolve(@CurrentUser() user: JwtUserPayload, @Param('id') id: string, @Body() body: any) {
    return this.service.managerResolveDispute(user, id, body);
  }

  @Roles('MANAGER')
  @Post('run-auto-confirm')
  triggerAutoConfirm() {
    return this.service.handleAutoConfirmTimeout();
  }
}

@Module({
  imports: [PackagesModule],
  controllers: [AttendanceController],
  providers: [AttendanceService],
  exports: [AttendanceService],
})
export class AttendanceModule {}
