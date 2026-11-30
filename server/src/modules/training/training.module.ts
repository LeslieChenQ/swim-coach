import {
  Injectable,
  BadRequestException,
  NotFoundException,
  ForbiddenException,
  Controller,
  Get,
  Post,
  Patch,
  Delete,
  Param,
  Body,
  Module,
} from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.module';
import { CurrentUser, JwtUserPayload, Roles } from '../../common/auth.common';

@Injectable()
export class TrainingService {
  constructor(private prisma: PrismaService) {}

  async getSkillTree(includeInactive = false) {
    return this.prisma.skillCategory.findMany({
      include: {
        nodes: {
          where: includeInactive ? {} : { isActive: true },
          orderBy: { sortOrder: 'asc' },
        },
      },
      orderBy: { sortOrder: 'asc' },
    });
  }

  async upsertCategory(body: { id?: string; name: string; code?: string; colorHex?: string; sortOrder?: number }) {
    if (!body.name?.trim()) throw new BadRequestException('技能分类名称不能为空');
    if (body.id) {
      return this.prisma.skillCategory.update({
        where: { id: body.id },
        data: {
          name: body.name.trim(),
          ...(body.colorHex ? { colorHex: body.colorHex } : {}),
          ...(body.sortOrder !== undefined ? { sortOrder: Number(body.sortOrder) } : {}),
        },
      });
    }
    const count = await this.prisma.skillCategory.count();
    return this.prisma.skillCategory.create({
      data: {
        name: body.name.trim(),
        code: body.code?.trim() || `CUSTOM_${Date.now()}`,
        colorHex: body.colorHex || '#0097A7',
        sortOrder: body.sortOrder ?? count + 1,
      },
    });
  }

  async createNode(body: { categoryId: string; name: string; description?: string; sortOrder?: number }) {
    if (!body.categoryId || !body.name?.trim()) {
      throw new BadRequestException('所属分类和节点名称不能为空');
    }
    const count = await this.prisma.skillNode.count({ where: { categoryId: body.categoryId } });
    return this.prisma.skillNode.create({
      data: {
        categoryId: body.categoryId,
        name: body.name.trim(),
        description: body.description,
        sortOrder: body.sortOrder ?? count + 1,
      },
    });
  }

  async updateNode(id: string, body: { name?: string; description?: string; sortOrder?: number; isActive?: boolean }) {
    return this.prisma.skillNode.update({
      where: { id },
      data: {
        ...(body.name !== undefined ? { name: body.name } : {}),
        ...(body.description !== undefined ? { description: body.description } : {}),
        ...(body.sortOrder !== undefined ? { sortOrder: Number(body.sortOrder) } : {}),
        ...(body.isActive !== undefined ? { isActive: Boolean(body.isActive) } : {}),
      },
    });
  }

  async deleteNode(id: string) {
    await this.prisma.skillNode.delete({ where: { id } });
    return { success: true };
  }

  async getStudentGrowth(user: JwtUserPayload, studentId: string) {
    const student = await this.prisma.student.findUnique({ where: { id: studentId } });
    if (!student) throw new NotFoundException('学员不存在');

    const isStaff = user.roles.includes('MANAGER') || user.roles.includes('COACH');
    if (!isStaff && student.guardianId !== user.userId && student.guardianPhone !== user.phone) {
      throw new ForbiddenException('无权查看他人成长档案');
    }

    const [categories, progressList, timings, historyRecords] = await Promise.all([
      this.getSkillTree(false),
      this.prisma.studentSkillProgress.findMany({ where: { studentId } }),
      this.prisma.swimTimingLog.findMany({
        where: { studentId },
        include: { recordedBy: { select: { id: true, name: true } } },
        orderBy: { recordedAt: 'asc' },
      }),
      this.prisma.attendanceRecord.findMany({
        where: {
          studentId,
          attendanceStatus: { in: ['PRESENT', 'ABSENT_DEDUCT'] },
        },
        include: {
          session: { include: { venue: true, coach: { select: { id: true, name: true } } } },
          timings: true,
        },
        orderBy: { createdAt: 'desc' },
        take: 40,
      }),
    ]);

    const progressMap = new Map(progressList.map((p) => [p.skillNodeId, p]));
    let totalNodes = 0;
    let masteredCount = 0;
    let practicingCount = 0;

    const skillTree = categories.map((cat) => {
      const nodes = cat.nodes.map((node) => {
        totalNodes++;
        const prog = progressMap.get(node.id);
        const status = prog?.status || 'NOT_STARTED';
        if (status === 'MASTERED') masteredCount++;
        if (status === 'PRACTICING') practicingCount++;
        return {
          ...node,
          status,
          updatedAt: prog?.updatedAt || null,
          note: prog?.note || null,
        };
      });
      const catMastered = nodes.filter((n) => n.status === 'MASTERED').length;
      return {
        ...cat,
        masteredCount: catMastered,
        totalCount: nodes.length,
        nodes,
      };
    });

    const totalDistanceMeters = historyRecords.reduce((sum, r) => sum + (r.distanceMeters || 0), 0);
    const totalPresentSessions = historyRecords.filter((r) => r.attendanceStatus === 'PRESENT').length;

    return {
      student,
      summary: {
        totalNodes,
        masteredCount,
        practicingCount,
        masteryRate: totalNodes > 0 ? Math.round((masteredCount / totalNodes) * 100) : 0,
        totalDistanceMeters,
        totalPresentSessions,
      },
      skillTree,
      timings,
      lessonHistory: historyRecords,
    };
  }

  async updateStudentSkill(
    staff: JwtUserPayload,
    studentId: string,
    body: { skillNodeId: string; status: 'NOT_STARTED' | 'PRACTICING' | 'MASTERED'; note?: string },
  ) {
    return this.prisma.studentSkillProgress.upsert({
      where: { studentId_skillNodeId: { studentId, skillNodeId: body.skillNodeId } },
      create: {
        studentId,
        skillNodeId: body.skillNodeId,
        status: body.status,
        note: body.note,
        updatedById: staff.userId,
      },
      update: {
        status: body.status,
        note: body.note,
        updatedById: staff.userId,
      },
    });
  }

  async addTimingLog(
    staff: JwtUserPayload,
    studentId: string,
    body: { stroke: string; distanceMeters: number; durationSeconds: number; note?: string },
  ) {
    if (!body.durationSeconds || !body.distanceMeters) {
      throw new BadRequestException('游进距离与用时秒数必须大于 0');
    }
    return this.prisma.swimTimingLog.create({
      data: {
        studentId,
        stroke: body.stroke,
        distanceMeters: Number(body.distanceMeters),
        durationSeconds: Number(body.durationSeconds),
        recordedById: staff.userId,
        note: body.note,
      },
    });
  }
}

@Controller('training')
export class TrainingController {
  constructor(private service: TrainingService) {}

  @Get('skill-tree')
  getTree() {
    return this.service.getSkillTree(true);
  }

  @Roles('MANAGER')
  @Post('categories')
  upsertCategory(@Body() body: any) {
    return this.service.upsertCategory(body);
  }

  @Roles('MANAGER')
  @Post('nodes')
  createNode(@Body() body: any) {
    return this.service.createNode(body);
  }

  @Roles('MANAGER')
  @Patch('nodes/:id')
  updateNode(@Param('id') id: string, @Body() body: any) {
    return this.service.updateNode(id, body);
  }

  @Roles('MANAGER')
  @Delete('nodes/:id')
  deleteNode(@Param('id') id: string) {
    return this.service.deleteNode(id);
  }

  @Get('student/:studentId/growth')
  getGrowth(@CurrentUser() user: JwtUserPayload, @Param('studentId') studentId: string) {
    return this.service.getStudentGrowth(user, studentId);
  }

  @Roles('MANAGER', 'COACH')
  @Post('student/:studentId/skills')
  updateSkill(@CurrentUser() user: JwtUserPayload, @Param('studentId') studentId: string, @Body() body: any) {
    return this.service.updateStudentSkill(user, studentId, body);
  }

  @Roles('MANAGER', 'COACH')
  @Post('student/:studentId/timings')
  addTiming(@CurrentUser() user: JwtUserPayload, @Param('studentId') studentId: string, @Body() body: any) {
    return this.service.addTimingLog(user, studentId, body);
  }
}

@Module({
  controllers: [TrainingController],
  providers: [TrainingService],
  exports: [TrainingService],
})
export class TrainingModule {}
