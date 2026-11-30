import {
  Injectable,
  BadRequestException,
  NotFoundException,
  ForbiddenException,
  Controller,
  Get,
  Post,
  Patch,
  Param,
  Body,
  Query,
  Module,
} from '@nestjs/common';
import * as bcrypt from 'bcryptjs';
import { PrismaService } from '../../prisma/prisma.module';
import { CurrentUser, JwtUserPayload, Roles, parseRoles } from '../../common/auth.common';

@Injectable()
export class UsersService {
  constructor(private prisma: PrismaService) {}

  async listCoaches() {
    const coaches = await this.prisma.user.findMany({
      where: { roles: { contains: 'COACH' } },
      include: {
        coachProfile: { include: { defaultVenue: true } },
        feeOverrides: { include: { template: true } },
      },
      orderBy: { createdAt: 'asc' },
    });
    return coaches.map((c) => ({
      id: c.id,
      phone: c.phone,
      name: c.name,
      roles: parseRoles(c.roles),
      isActive: c.isActive,
      avatarColor: c.avatarColor,
      coachProfile: c.coachProfile,
      feeOverrides: c.feeOverrides,
    }));
  }

  async upsertCoach(body: {
    id?: string;
    phone: string;
    name: string;
    password?: string;
    isManagerAlso?: boolean;
    title?: string;
    specialties?: string;
    certificates?: string;
    bio?: string;
    defaultVenueId?: string;
    isActive?: boolean;
  }) {
    if (!body.phone || !body.name) {
      throw new BadRequestException('教练姓名与手机号不能为空');
    }
    const rolesStr = body.isManagerAlso ? 'MANAGER,COACH' : 'COACH';
    if (body.id) {
      const updated = await this.prisma.user.update({
        where: { id: body.id },
        data: {
          phone: body.phone,
          name: body.name,
          roles: rolesStr,
          ...(body.isActive !== undefined ? { isActive: body.isActive } : {}),
          ...(body.password ? { passwordHash: await bcrypt.hash(body.password, 10) } : {}),
          coachProfile: {
            upsert: {
              create: {
                title: body.title || '高级游泳教练',
                specialties: body.specialties || '蛙泳,自由泳',
                certificates: body.certificates,
                bio: body.bio,
                defaultVenueId: body.defaultVenueId || null,
              },
              update: {
                ...(body.title !== undefined ? { title: body.title } : {}),
                ...(body.specialties !== undefined ? { specialties: body.specialties } : {}),
                ...(body.certificates !== undefined ? { certificates: body.certificates } : {}),
                ...(body.bio !== undefined ? { bio: body.bio } : {}),
                defaultVenueId: body.defaultVenueId || null,
              },
            },
          },
        },
        include: { coachProfile: true },
      });
      return updated;
    }

    const existing = await this.prisma.user.findUnique({ where: { phone: body.phone } });
    const pwdHash = await bcrypt.hash(body.password || '123456', 10);
    if (existing) {
      const mergedRoles = Array.from(new Set([...parseRoles(existing.roles), ...parseRoles(rolesStr)])).join(',');
      return this.prisma.user.update({
        where: { id: existing.id },
        data: {
          name: body.name,
          roles: mergedRoles,
          coachProfile: {
            upsert: {
              create: {
                title: body.title || '高级游泳教练',
                specialties: body.specialties || '蛙泳,自由泳',
                certificates: body.certificates,
                bio: body.bio,
                defaultVenueId: body.defaultVenueId || null,
              },
              update: {
                title: body.title || '高级游泳教练',
                specialties: body.specialties || '蛙泳,自由泳',
                defaultVenueId: body.defaultVenueId || null,
              },
            },
          },
        },
        include: { coachProfile: true },
      });
    }

    return this.prisma.user.create({
      data: {
        phone: body.phone,
        name: body.name,
        passwordHash: pwdHash,
        roles: rolesStr,
        avatarColor: '#0097A7',
        coachProfile: {
          create: {
            title: body.title || '高级游泳教练',
            specialties: body.specialties || '蛙泳,自由泳',
            certificates: body.certificates,
            bio: body.bio,
            defaultVenueId: body.defaultVenueId || null,
          },
        },
      },
      include: { coachProfile: true },
    });
  }

  async setCoachFeeOverride(coachId: string, templateId: string, feePerLesson: number) {
    return this.prisma.coachFeeOverride.upsert({
      where: { coachId_templateId: { coachId, templateId } },
      create: { coachId, templateId, feePerLesson },
      update: { feePerLesson },
    });
  }

  async listStudents(user: JwtUserPayload, keyword?: string) {
    const isStaff = user.roles.includes('MANAGER') || user.roles.includes('COACH');
    const where: any = { isActive: true };
    if (!isStaff) {
      where.OR = [{ guardianId: user.userId }, { guardianPhone: user.phone }];
    } else if (keyword?.trim()) {
      where.OR = [
        { name: { contains: keyword.trim() } },
        { guardianPhone: { contains: keyword.trim() } },
        { guardianName: { contains: keyword.trim() } },
      ];
    }

    return this.prisma.student.findMany({
      where,
      include: {
        packages: {
          where: { approvalStatus: 'APPROVED' },
          include: {
            template: true,
            primaryCoach: { select: { id: true, name: true, phone: true } },
            substituteCoach: { select: { id: true, name: true } },
            venue: true,
          },
          orderBy: { createdAt: 'desc' },
        },
        skillProgress: { include: { skillNode: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async createStudent(
    user: JwtUserPayload,
    body: {
      name: string;
      gender?: string;
      birthDate?: string;
      levelTag?: string;
      healthNotes?: string;
      guardianPhone?: string;
      guardianName?: string;
    },
  ) {
    if (!body.name?.trim()) {
      throw new BadRequestException('请填写学员姓名');
    }
    const isStaff = user.roles.includes('MANAGER') || user.roles.includes('COACH');
    const guardianPhone = isStaff ? body.guardianPhone?.trim() || user.phone : user.phone;
    if (!/^1\d{10}$/.test(guardianPhone)) {
      throw new BadRequestException('请填写有效的家长 11 位手机号');
    }

    const matchedGuardian = await this.prisma.user.findUnique({ where: { phone: guardianPhone } });

    return this.prisma.student.create({
      data: {
        name: body.name.trim(),
        gender: body.gender || 'M',
        birthDate: body.birthDate,
        levelTag: body.levelTag || '零基础',
        healthNotes: body.healthNotes,
        guardianPhone,
        guardianName: body.guardianName || matchedGuardian?.name || (isStaff ? undefined : user.name),
        guardianId: matchedGuardian?.id || (isStaff ? null : user.userId),
      },
    });
  }

  async updateStudent(
    user: JwtUserPayload,
    id: string,
    body: {
      name?: string;
      gender?: string;
      birthDate?: string;
      levelTag?: string;
      healthNotes?: string;
      guardianName?: string;
    },
  ) {
    const st = await this.prisma.student.findUnique({ where: { id } });
    if (!st) throw new NotFoundException('学员不存在');
    const isStaff = user.roles.includes('MANAGER') || user.roles.includes('COACH');
    if (!isStaff && st.guardianId !== user.userId && st.guardianPhone !== user.phone) {
      throw new ForbiddenException('无权修改该学员档案');
    }
    return this.prisma.student.update({
      where: { id },
      data: {
        ...(body.name !== undefined ? { name: body.name } : {}),
        ...(body.gender !== undefined ? { gender: body.gender } : {}),
        ...(body.birthDate !== undefined ? { birthDate: body.birthDate } : {}),
        ...(body.levelTag !== undefined ? { levelTag: body.levelTag } : {}),
        ...(body.healthNotes !== undefined ? { healthNotes: body.healthNotes } : {}),
        ...(body.guardianName !== undefined ? { guardianName: body.guardianName } : {}),
      },
    });
  }
}

@Controller('users')
export class UsersController {
  constructor(private service: UsersService) {}

  @Get('coaches')
  listCoaches() {
    return this.service.listCoaches();
  }

  @Roles('MANAGER')
  @Post('coaches')
  upsertCoach(@Body() body: any) {
    return this.service.upsertCoach(body);
  }

  @Roles('MANAGER')
  @Post('coaches/:coachId/fee-override')
  setFeeOverride(
    @Param('coachId') coachId: string,
    @Body() body: { templateId: string; feePerLesson: number },
  ) {
    return this.service.setCoachFeeOverride(coachId, body.templateId, Number(body.feePerLesson));
  }

  @Get('students')
  listStudents(@CurrentUser() user: JwtUserPayload, @Query('keyword') keyword?: string) {
    return this.service.listStudents(user, keyword);
  }

  @Post('students')
  createStudent(@CurrentUser() user: JwtUserPayload, @Body() body: any) {
    return this.service.createStudent(user, body);
  }

  @Patch('students/:id')
  updateStudent(@CurrentUser() user: JwtUserPayload, @Param('id') id: string, @Body() body: any) {
    return this.service.updateStudent(user, id, body);
  }
}

@Module({
  controllers: [UsersController],
  providers: [UsersService],
  exports: [UsersService],
})
export class UsersModule {}
