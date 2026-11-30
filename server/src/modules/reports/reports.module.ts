import { Injectable, Controller, Get, Query, Module } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.module';
import { CurrentUser, JwtUserPayload, Roles } from '../../common/auth.common';

@Injectable()
export class ReportsService {
  constructor(private prisma: PrismaService) {}

  async getManagerDashboard(venueId?: string) {
    const now = new Date();
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
    const setting = await this.prisma.clubSetting.findUnique({ where: { id: 'default' } });
    const threshold = setting?.lowBalanceThreshold ?? 3;

    const pkgWhereApproved: any = { approvalStatus: 'APPROVED', ...(venueId ? { venueId } : {}) };

    const [
      approvedPackages,
      pendingApprovalsCount,
      pendingLeavesCount,
      disputedCount,
      pendingConfirmCount,
      monthAttendances,
      venues,
      studentsCount,
    ] = await Promise.all([
      this.prisma.enrollmentPackage.findMany({
        where: pkgWhereApproved,
        include: { student: true, template: true, primaryCoach: { select: { id: true, name: true } }, venue: true },
      }),
      this.prisma.enrollmentPackage.count({ where: { approvalStatus: 'PENDING_APPROVAL' } }),
      this.prisma.attendanceRecord.count({ where: { attendanceStatus: 'LEAVE_PENDING' } }),
      this.prisma.attendanceRecord.count({ where: { deductStatus: 'DISPUTED' } }),
      this.prisma.attendanceRecord.count({ where: { deductStatus: 'PENDING_CONFIRM' } }),
      this.prisma.attendanceRecord.findMany({
        where: {
          deductStatus: 'CONFIRMED',
          confirmedAt: { gte: monthStart },
          ...(venueId ? { session: { venueId } } : {}),
        },
        include: { session: true },
      }),
      this.prisma.venue.findMany({ where: { isActive: true } }),
      this.prisma.student.count({ where: { isActive: true } }),
    ]);

    let totalRevenue = 0;
    let monthRevenue = 0;
    let remainingLiabilityLessons = 0;
    const lowBalancePackages: any[] = [];

    for (const pkg of approvedPackages) {
      totalRevenue += pkg.paidAmount;
      if (pkg.approvedAt && pkg.approvedAt >= monthStart) {
        monthRevenue += pkg.paidAmount;
      }
      const unconsumed = Math.max(0, pkg.totalLessons - pkg.consumedLessons);
      if (pkg.status === 'ACTIVE') {
        remainingLiabilityLessons += unconsumed;
        const available = pkg.totalLessons - pkg.consumedLessons - pkg.pendingConfirmLessons;
        if (available <= threshold) {
          lowBalancePackages.push({
            id: pkg.id,
            studentName: pkg.student.name,
            guardianPhone: pkg.student.guardianPhone,
            templateName: pkg.template.name,
            coachName: pkg.primaryCoach?.name || '未绑定',
            venueName: pkg.venue?.name || '通用',
            totalLessons: pkg.totalLessons,
            consumedLessons: pkg.consumedLessons,
            availableLessons: available,
          });
        }
      }
    }

    const monthCoachPayroll = monthAttendances.reduce((sum, a) => sum + (a.coachFeeEarned || 0), 0);

    const venueBreakdown = await Promise.all(
      venues.map(async (v) => {
        const [confirmedCount, scheduledCount] = await Promise.all([
          this.prisma.attendanceRecord.count({
            where: { deductStatus: 'CONFIRMED', session: { venueId: v.id } },
          }),
          this.prisma.lessonSession.count({
            where: { venueId: v.id, status: 'SCHEDULED', startTime: { gte: now } },
          }),
        ]);
        return {
          venueId: v.id,
          venueName: v.name,
          confirmedLessons: confirmedCount,
          upcomingSessions: scheduledCount,
        };
      }),
    );

    return {
      overview: {
        studentsCount,
        monthRevenue,
        totalRevenue,
        monthConfirmedLessons: monthAttendances.length,
        monthCoachPayroll,
        remainingLiabilityLessons,
        pendingApprovalsCount,
        pendingLeavesCount,
        disputedCount,
        pendingConfirmCount,
      },
      lowBalancePackages,
      venueBreakdown,
    };
  }

  async getCoachPayroll(user: JwtUserPayload, month?: string, roleView?: string) {
    const now = new Date();
    let year = now.getFullYear();
    let mon = now.getMonth();
    if (month && /^\d{4}-\d{2}$/.test(month)) {
      const parts = month.split('-').map(Number);
      year = parts[0];
      mon = parts[1] - 1;
    }
    const start = new Date(year, mon, 1);
    const end = new Date(year, mon + 1, 1);

    const isManagerView = user.roles.includes('MANAGER') && roleView !== 'COACH';
    const coaches = await this.prisma.user.findMany({
      where: isManagerView ? { roles: { contains: 'COACH' } } : { id: user.userId },
      include: { coachProfile: { include: { defaultVenue: true } } },
    });

    const results = [];
    for (const coach of coaches) {
      const records = await this.prisma.attendanceRecord.findMany({
        where: {
          session: { coachId: coach.id, startTime: { gte: start, lt: end } },
          deductStatus: { in: ['CONFIRMED', 'PENDING_CONFIRM'] },
        },
        include: {
          student: true,
          session: { include: { venue: true } },
          package: { include: { template: true } },
        },
        orderBy: { createdAt: 'desc' },
      });

      let oneOnOneConfirmed = 0;
      let smallGroupConfirmed = 0;
      let longTermConfirmed = 0;
      let confirmedFeeTotal = 0;
      let pendingConfirmCount = 0;
      let pendingFeeTotal = 0;

      for (const r of records) {
        if (r.deductStatus === 'CONFIRMED') {
          confirmedFeeTotal += r.coachFeeEarned;
          if (r.session.classType === 'ONE_ON_ONE') oneOnOneConfirmed++;
          else if (r.session.classType === 'SMALL_GROUP') smallGroupConfirmed++;
          else longTermConfirmed++;
        } else if (r.deductStatus === 'PENDING_CONFIRM') {
          pendingConfirmCount++;
          pendingFeeTotal += r.coachFeeEarned;
        }
      }

      results.push({
        coachId: coach.id,
        coachName: coach.name,
        phone: coach.phone,
        title: coach.coachProfile?.title || '游泳教练',
        venueName: coach.coachProfile?.defaultVenue?.name || '多馆执教',
        oneOnOneConfirmed,
        smallGroupConfirmed,
        longTermConfirmed,
        totalConfirmedLessons: oneOnOneConfirmed + smallGroupConfirmed + longTermConfirmed,
        confirmedFeeTotal,
        pendingConfirmCount,
        pendingFeeTotal,
        records: records.map((r) => ({
          id: r.id,
          studentName: r.student.name,
          sessionTitle: r.session.title,
          classType: r.session.classType,
          venueName: r.session.venue.name,
          startTime: r.session.startTime,
          deductStatus: r.deductStatus,
          feeEarned: r.coachFeeEarned,
        })),
      });
    }

    return {
      month: `${year}-${String(mon + 1).padStart(2, '0')}`,
      coaches: results,
    };
  }
}

@Controller('reports')
export class ReportsController {
  constructor(private service: ReportsService) {}

  @Roles('MANAGER')
  @Get('dashboard')
  dashboard(@Query('venueId') venueId?: string) {
    return this.service.getManagerDashboard(venueId);
  }

  @Roles('MANAGER', 'COACH')
  @Get('coach-payroll')
  payroll(@CurrentUser() user: JwtUserPayload, @Query('month') month?: string, @Query('roleView') roleView?: string) {
    return this.service.getCoachPayroll(user, month, roleView);
  }
}

@Module({
  controllers: [ReportsController],
  providers: [ReportsService],
})
export class ReportsModule {}
