import {
  Injectable,
  BadRequestException,
  NotFoundException,
  ForbiddenException,
  Controller,
  Get,
  Post,
  Delete,
  Param,
  Body,
  Query,
  Module,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.module';
import { NotificationsService } from '../notifications/notifications.module';
import { CurrentUser, JwtUserPayload, Roles } from '../../common/auth.common';

@Injectable()
export class SchedulingService {
  constructor(
    private prisma: PrismaService,
    private notifications: NotificationsService,
  ) {}

  async listSlots(query: { coachId?: string; venueId?: string; dateFrom?: string; dateTo?: string; status?: string }) {
    const where: any = {};
    if (query.coachId) where.coachId = query.coachId;
    if (query.venueId) where.venueId = query.venueId;
    if (query.status) where.status = query.status;
    if (query.dateFrom || query.dateTo) {
      where.startTime = {};
      if (query.dateFrom) where.startTime.gte = new Date(query.dateFrom);
      if (query.dateTo) where.startTime.lte = new Date(query.dateTo);
    } else {
      where.startTime = { gte: new Date(Date.now() - 24 * 3600 * 1000) };
    }

    return this.prisma.coachSlot.findMany({
      where,
      include: {
        coach: { select: { id: true, name: true, avatarColor: true, coachProfile: true } },
        venue: true,
      },
      orderBy: { startTime: 'asc' },
    });
  }

  async batchCreateSlots(
    user: JwtUserPayload,
    body: {
      coachId?: string;
      venueId: string;
      dates: string[]; // ['2026-11-26', '2026-11-27']
      hours: number[]; // [10, 14, 16, 17]
      durationMinutes?: number;
    },
  ) {
    const targetCoachId = user.roles.includes('MANAGER') && body.coachId ? body.coachId : user.userId;
    if (!body.venueId || !Array.isArray(body.dates) || !Array.isArray(body.hours)) {
      throw new BadRequestException('请选择泳馆、日期与开放小时段');
    }
    const durationMs = Number(body.durationMinutes || 60) * 60 * 1000;
    const created: any[] = [];

    for (const dateStr of body.dates) {
      const [y, m, d] = dateStr.split('-').map(Number);
      for (const h of body.hours) {
        const startTime = new Date(y, m - 1, d, Math.floor(h), Math.round((h % 1) * 60), 0);
        const endTime = new Date(startTime.getTime() + durationMs);
        const conflict = await this.prisma.coachSlot.findFirst({
          where: {
            coachId: targetCoachId,
            status: { in: ['OPEN', 'BOOKED'] },
            startTime: { lt: endTime },
            endTime: { gt: startTime },
          },
        });
        if (!conflict) {
          const slot = await this.prisma.coachSlot.create({
            data: { coachId: targetCoachId, venueId: body.venueId, startTime, endTime, status: 'OPEN' },
          });
          created.push(slot);
        }
      }
    }
    return { createdCount: created.length, slots: created };
  }

  async deleteSlot(user: JwtUserPayload, slotId: string) {
    const slot = await this.prisma.coachSlot.findUnique({ where: { id: slotId } });
    if (!slot) throw new NotFoundException('时段不存在');
    if (!user.roles.includes('MANAGER') && slot.coachId !== user.userId) {
      throw new ForbiddenException('无权删除其他教练的时段');
    }
    if (slot.status === 'BOOKED') {
      throw new BadRequestException('该时段已有预约课次，请先协调取消课次后再关闭时段');
    }
    await this.prisma.coachSlot.delete({ where: { id: slotId } });
    return { success: true };
  }

  async bookOneOnOne(user: JwtUserPayload, body: { slotId: string; studentId: string; packageId: string }) {
    const [slot, pkg, student] = await Promise.all([
      this.prisma.coachSlot.findUnique({
        where: { id: body.slotId },
        include: { venue: true, coach: { select: { id: true, name: true } } },
      }),
      this.prisma.enrollmentPackage.findUnique({
        where: { id: body.packageId },
        include: { template: true },
      }),
      this.prisma.student.findUnique({ where: { id: body.studentId } }),
    ]);

    if (!slot || slot.status !== 'OPEN') {
      throw new BadRequestException('该时段已被预约或已关闭，请刷新选择其他时段');
    }
    if (!student || !pkg || pkg.studentId !== student.id) {
      throw new BadRequestException('学员与所选课包不匹配');
    }
    if (pkg.approvalStatus !== 'APPROVED' || pkg.status !== 'ACTIVE') {
      throw new BadRequestException('该课包尚未审批生效或已结课');
    }
    if (pkg.classType !== 'ONE_ON_ONE') {
      throw new BadRequestException('仅 1对1 私教课包可自助预约时段，小班与长训按固定班课表出勤');
    }

    const isStaff = user.roles.includes('MANAGER') || user.roles.includes('COACH');
    if (!isStaff) {
      if (student.guardianId !== user.userId && student.guardianPhone !== user.phone) {
        throw new ForbiddenException('仅能为名下学员约课');
      }
      const allowedCoaches = [pkg.primaryCoachId, pkg.substituteCoachId].filter(Boolean);
      if (allowedCoaches.length > 0 && !allowedCoaches.includes(slot.coachId)) {
        throw new BadRequestException('该1对1课包已绑定专属主教练，如需约其他代课教练请联系馆长授权');
      }
    }

    // 检查剩余可约课时（防止超额预约）
    const activeBookedCount = await this.prisma.attendanceRecord.count({
      where: {
        packageId: pkg.id,
        attendanceStatus: { in: ['BOOKED', 'LEAVE_PENDING'] },
        session: { status: 'SCHEDULED' },
      },
    });
    const availableToBook = pkg.totalLessons - pkg.consumedLessons - pkg.pendingConfirmLessons - activeBookedCount;
    if (availableToBook <= 0) {
      throw new BadRequestException('当前课包剩余可排课时不足，请先确认待消课记录或续费');
    }

    const session = await this.prisma.$transaction(async (tx) => {
      const freshSlot = await tx.coachSlot.findUnique({ where: { id: slot.id } });
      if (!freshSlot || freshSlot.status !== 'OPEN') {
        throw new BadRequestException('手慢了一步，该时段刚刚被预约');
      }
      await tx.coachSlot.update({ where: { id: slot.id }, data: { status: 'BOOKED' } });
      const createdSession = await tx.lessonSession.create({
        data: {
          classType: 'ONE_ON_ONE',
          venueId: slot.venueId,
          coachId: slot.coachId,
          slotId: slot.id,
          title: `1对1私教 - ${student.name}`,
          startTime: slot.startTime,
          endTime: slot.endTime,
          status: 'SCHEDULED',
          attendances: {
            create: {
              studentId: student.id,
              packageId: pkg.id,
              attendanceStatus: 'BOOKED',
            },
          },
        },
        include: { venue: true, coach: { select: { id: true, name: true } }, attendances: { include: { student: true } } },
      });
      return createdSession;
    });

    const timeStr = `${slot.startTime.getMonth() + 1}月${slot.startTime.getDate()}日 ${String(slot.startTime.getHours()).padStart(2, '0')}:${String(slot.startTime.getMinutes()).padStart(2, '0')}`;
    await this.notifications.notifyUser({
      userId: slot.coachId,
      type: 'BOOKING',
      title: `新预约提醒：${student.name}（1对1私教）`,
      content: `时间：${timeStr}，地点：${slot.venue.name}。`,
      relatedType: 'SESSION',
      relatedId: session.id,
    });
    if (student.guardianId && student.guardianId !== user.userId) {
      await this.notifications.notifyUser({
        userId: student.guardianId,
        type: 'BOOKING',
        title: `约课成功：${student.name} 1对1私教`,
        content: `${slot.coach.name} 已为您排入 ${timeStr}（${slot.venue.name}）课程，请带好泳具准时到场。`,
        relatedType: 'SESSION',
        relatedId: session.id,
      });
    }

    return session;
  }

  async listFixedClasses(venueId?: string) {
    return this.prisma.fixedClass.findMany({
      where: venueId ? { venueId } : {},
      include: {
        venue: true,
        coach: { select: { id: true, name: true, phone: true } },
        members: {
          include: {
            student: true,
            package: { include: { template: true } },
          },
        },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async createFixedClass(body: {
    name: string;
    classType: 'SMALL_GROUP' | 'LONG_TERM';
    venueId: string;
    coachId: string;
    maxCapacity?: number;
    scheduleRuleDesc?: string;
  }) {
    if (!body.name?.trim() || !body.venueId || !body.coachId) {
      throw new BadRequestException('班级名称、泳馆与主责教练不能为空');
    }
    return this.prisma.fixedClass.create({
      data: {
        name: body.name.trim(),
        classType: body.classType,
        venueId: body.venueId,
        coachId: body.coachId,
        maxCapacity: Number(body.maxCapacity || (body.classType === 'SMALL_GROUP' ? 4 : 12)),
        scheduleRuleDesc: body.scheduleRuleDesc,
      },
      include: { venue: true, coach: { select: { id: true, name: true } } },
    });
  }

  async addFixedClassMember(fixedClassId: string, body: { studentId: string; packageId: string }) {
    const fc = await this.prisma.fixedClass.findUnique({
      where: { id: fixedClassId },
      include: { members: true },
    });
    if (!fc) throw new NotFoundException('固定班级不存在');
    if (fc.members.length >= fc.maxCapacity) {
      throw new BadRequestException(`该班级已满员（上限 ${fc.maxCapacity} 人）`);
    }
    const pkg = await this.prisma.enrollmentPackage.findUnique({ where: { id: body.packageId } });
    if (!pkg || pkg.studentId !== body.studentId || pkg.approvalStatus !== 'APPROVED') {
      throw new BadRequestException('请选择该学员名下已审批生效的对应课包');
    }

    const member = await this.prisma.fixedClassMember.upsert({
      where: { fixedClassId_studentId: { fixedClassId, studentId: body.studentId } },
      create: { fixedClassId, studentId: body.studentId, packageId: body.packageId },
      update: { packageId: body.packageId },
      include: { student: true, package: true },
    });

    // 自动将该学员同步加入未来尚未开始的该班课次中
    const futureSessions = await this.prisma.lessonSession.findMany({
      where: { fixedClassId, status: 'SCHEDULED', startTime: { gt: new Date() } },
    });
    for (const s of futureSessions) {
      await this.prisma.attendanceRecord.upsert({
        where: { sessionId_studentId: { sessionId: s.id, studentId: body.studentId } },
        create: { sessionId: s.id, studentId: body.studentId, packageId: body.packageId, attendanceStatus: 'BOOKED' },
        update: { packageId: body.packageId },
      });
    }

    return member;
  }

  async removeFixedClassMember(fixedClassId: string, studentId: string) {
    await this.prisma.fixedClassMember.deleteMany({ where: { fixedClassId, studentId } });
    return { success: true };
  }

  async generateFixedClassSessions(
    fixedClassId: string,
    body: {
      startDate: string; // '2026-11-26'
      weeks: number;     // 生成未来几周，如 4 周
      weekdays: number[]; // JS getDay(): 0(周日)..6(周六), 如 [3, 6] 代表周三、周六
      startHour: number; // 如 18.5 代表 18:30
      durationMinutes?: number; // 如 90
    },
  ) {
    const fc = await this.prisma.fixedClass.findUnique({
      where: { id: fixedClassId },
      include: { members: true },
    });
    if (!fc) throw new NotFoundException('班级不存在');
    const weeks = Math.min(Math.max(Number(body.weeks || 2), 1), 12);
    const durationMs = Number(body.durationMinutes || 90) * 60 * 1000;
    const [sy, sm, sd] = body.startDate.split('-').map(Number);
    const startBase = new Date(sy, sm - 1, sd);
    const createdSessions: any[] = [];

    for (let d = 0; d < weeks * 7; d++) {
      const day = new Date(startBase.getTime() + d * 24 * 3600 * 1000);
      if (!body.weekdays.includes(day.getDay())) continue;
      const startTime = new Date(
        day.getFullYear(),
        day.getMonth(),
        day.getDate(),
        Math.floor(body.startHour),
        Math.round((body.startHour % 1) * 60),
        0,
      );
      const endTime = new Date(startTime.getTime() + durationMs);

      const exists = await this.prisma.lessonSession.findFirst({
        where: { fixedClassId: fc.id, startTime },
      });
      if (exists) continue;

      const session = await this.prisma.lessonSession.create({
        data: {
          classType: fc.classType,
          venueId: fc.venueId,
          coachId: fc.coachId,
          fixedClassId: fc.id,
          title: fc.name,
          startTime,
          endTime,
          status: 'SCHEDULED',
          attendances: {
            create: fc.members.map((m) => ({
              studentId: m.studentId,
              packageId: m.packageId,
              attendanceStatus: 'BOOKED',
            })),
          },
        },
      });
      createdSessions.push(session);
    }

    return { createdCount: createdSessions.length, sessions: createdSessions };
  }

  async listSessions(
    user: JwtUserPayload,
    query: { venueId?: string; coachId?: string; studentId?: string; dateFrom?: string; dateTo?: string; roleView?: string },
  ) {
    const where: any = {};
    if (query.venueId) where.venueId = query.venueId;
    if (query.dateFrom || query.dateTo) {
      where.startTime = {};
      if (query.dateFrom) where.startTime.gte = new Date(query.dateFrom);
      if (query.dateTo) where.startTime.lte = new Date(query.dateTo);
    }

    const activeView = query.roleView || (user.roles.includes('MANAGER') ? 'MANAGER' : user.roles.includes('COACH') ? 'COACH' : 'PARENT');

    if (activeView === 'MANAGER' && user.roles.includes('MANAGER')) {
      if (query.coachId) where.coachId = query.coachId;
      if (query.studentId) where.attendances = { some: { studentId: query.studentId } };
    } else if (activeView === 'COACH' && user.roles.includes('COACH')) {
      where.coachId = user.userId;
    } else {
      where.attendances = {
        some: query.studentId
          ? { studentId: query.studentId, student: { OR: [{ guardianId: user.userId }, { guardianPhone: user.phone }] } }
          : { student: { OR: [{ guardianId: user.userId }, { guardianPhone: user.phone }] } },
      };
    }

    return this.prisma.lessonSession.findMany({
      where,
      include: {
        venue: true,
        coach: { select: { id: true, name: true, phone: true, avatarColor: true } },
        fixedClass: true,
        attendances: {
          include: {
            student: true,
            package: { include: { template: true } },
            timings: true,
          },
        },
      },
      orderBy: { startTime: 'asc' },
    });
  }
}

@Controller('scheduling')
export class SchedulingController {
  constructor(private service: SchedulingService) {}

  @Get('slots')
  listSlots(@Query() query: any) {
    return this.service.listSlots(query);
  }

  @Roles('MANAGER', 'COACH')
  @Post('slots/batch')
  batchSlots(@CurrentUser() user: JwtUserPayload, @Body() body: any) {
    return this.service.batchCreateSlots(user, body);
  }

  @Roles('MANAGER', 'COACH')
  @Delete('slots/:id')
  deleteSlot(@CurrentUser() user: JwtUserPayload, @Param('id') id: string) {
    return this.service.deleteSlot(user, id);
  }

  @Post('book-1v1')
  bookOneOnOne(@CurrentUser() user: JwtUserPayload, @Body() body: any) {
    return this.service.bookOneOnOne(user, body);
  }

  @Get('fixed-classes')
  listFixedClasses(@Query('venueId') venueId?: string) {
    return this.service.listFixedClasses(venueId);
  }

  @Roles('MANAGER', 'COACH')
  @Post('fixed-classes')
  createFixedClass(@Body() body: any) {
    return this.service.createFixedClass(body);
  }

  @Roles('MANAGER', 'COACH')
  @Post('fixed-classes/:id/members')
  addMember(@Param('id') id: string, @Body() body: any) {
    return this.service.addFixedClassMember(id, body);
  }

  @Roles('MANAGER', 'COACH')
  @Delete('fixed-classes/:id/members/:studentId')
  removeMember(@Param('id') id: string, @Param('studentId') studentId: string) {
    return this.service.removeFixedClassMember(id, studentId);
  }

  @Roles('MANAGER', 'COACH')
  @Post('fixed-classes/:id/generate-sessions')
  generateSessions(@Param('id') id: string, @Body() body: any) {
    return this.service.generateFixedClassSessions(id, body);
  }

  @Get('sessions')
  listSessions(@CurrentUser() user: JwtUserPayload, @Query() query: any) {
    return this.service.listSessions(user, query);
  }
}

@Module({
  controllers: [SchedulingController],
  providers: [SchedulingService],
  exports: [SchedulingService],
})
export class SchedulingModule {}
