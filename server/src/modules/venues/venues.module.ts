import { Injectable, BadRequestException, Controller, Get, Post, Patch, Param, Body, Module } from '@nestjs/common';
import { PrismaService } from '../../prisma/prisma.module';
import { Roles } from '../../common/auth.common';

@Injectable()
export class VenuesService {
  constructor(private prisma: PrismaService) {}

  async getClubSettings() {
    return this.prisma.clubSetting.upsert({
      where: { id: 'default' },
      update: {},
      create: { id: 'default' },
    });
  }

  async updateClubSettings(body: {
    clubName?: string;
    freeCancelHours?: number;
    autoConfirmHours?: number;
    lowBalanceThreshold?: number;
  }) {
    return this.prisma.clubSetting.upsert({
      where: { id: 'default' },
      create: {
        id: 'default',
        clubName: body.clubName || '青橙游泳俱乐部',
        freeCancelHours: body.freeCancelHours ?? 6,
        autoConfirmHours: body.autoConfirmHours ?? 24,
        lowBalanceThreshold: body.lowBalanceThreshold ?? 3,
      },
      update: {
        ...(body.clubName !== undefined ? { clubName: body.clubName } : {}),
        ...(body.freeCancelHours !== undefined ? { freeCancelHours: Number(body.freeCancelHours) } : {}),
        ...(body.autoConfirmHours !== undefined ? { autoConfirmHours: Number(body.autoConfirmHours) } : {}),
        ...(body.lowBalanceThreshold !== undefined ? { lowBalanceThreshold: Number(body.lowBalanceThreshold) } : {}),
      },
    });
  }

  async listVenues(includeInactive = false) {
    return this.prisma.venue.findMany({
      where: includeInactive ? {} : { isActive: true },
      orderBy: { createdAt: 'asc' },
    });
  }

  async createVenue(body: {
    name: string;
    address: string;
    phone?: string;
    openTime?: string;
    closeTime?: string;
    laneCount?: number;
    notes?: string;
  }) {
    if (!body.name?.trim() || !body.address?.trim()) {
      throw new BadRequestException('泳馆名称和地址不能为空');
    }
    return this.prisma.venue.create({
      data: {
        name: body.name.trim(),
        address: body.address.trim(),
        phone: body.phone,
        openTime: body.openTime || '09:00',
        closeTime: body.closeTime || '21:00',
        laneCount: Number(body.laneCount || 6),
        notes: body.notes,
      },
    });
  }

  async updateVenue(id: string, body: any) {
    return this.prisma.venue.update({
      where: { id },
      data: {
        ...(body.name !== undefined ? { name: body.name } : {}),
        ...(body.address !== undefined ? { address: body.address } : {}),
        ...(body.phone !== undefined ? { phone: body.phone } : {}),
        ...(body.openTime !== undefined ? { openTime: body.openTime } : {}),
        ...(body.closeTime !== undefined ? { closeTime: body.closeTime } : {}),
        ...(body.laneCount !== undefined ? { laneCount: Number(body.laneCount) } : {}),
        ...(body.notes !== undefined ? { notes: body.notes } : {}),
        ...(body.isActive !== undefined ? { isActive: Boolean(body.isActive) } : {}),
      },
    });
  }
}

@Controller('venues')
export class VenuesController {
  constructor(private service: VenuesService) {}

  @Get('settings')
  getSettings() {
    return this.service.getClubSettings();
  }

  @Roles('MANAGER')
  @Patch('settings')
  updateSettings(@Body() body: any) {
    return this.service.updateClubSettings(body);
  }

  @Get()
  list() {
    return this.service.listVenues(true);
  }

  @Roles('MANAGER')
  @Post()
  create(@Body() body: any) {
    return this.service.createVenue(body);
  }

  @Roles('MANAGER')
  @Patch(':id')
  update(@Param('id') id: string, @Body() body: any) {
    return this.service.updateVenue(id, body);
  }
}

@Module({
  controllers: [VenuesController],
  providers: [VenuesService],
  exports: [VenuesService],
})
export class VenuesModule {}
