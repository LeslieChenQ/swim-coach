import { Global, Injectable, Logger, Controller, Get, Patch, Param, Post, Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PrismaService } from '../../prisma/prisma.module';
import { CurrentUser, JwtUserPayload } from '../../common/auth.common';

export interface PushProvider {
  sendPush(userId: string, title: string, content: string, extras?: Record<string, any>): Promise<boolean>;
}

@Injectable()
export class PushAdapterService implements PushProvider {
  private readonly logger = new Logger(PushAdapterService.name);

  constructor(private config: ConfigService) {}

  async sendPush(userId: string, title: string, content: string, extras?: Record<string, any>): Promise<boolean> {
    const provider = this.config.get<string>('PUSH_PROVIDER', 'mock');
    if (provider === 'mock') {
      this.logger.debug(`[MockPush -> ${userId}] ${title}: ${content}`);
      return true;
    }
    // 预留极光推送 (JPush REST v3) / 个推 (GeTui v2) 标准 HTTP 接入位
    const appKey = this.config.get<string>('PUSH_APP_KEY');
    const masterSecret = this.config.get<string>('PUSH_MASTER_SECRET');
    if (!appKey || !masterSecret) {
      this.logger.warn(`Push provider ${provider} 未配置密钥，已降级为站内信通知`);
      return false;
    }
    this.logger.log(`[${provider.toUpperCase()} Push -> ${userId}] ${title}`);
    return true;
  }
}

@Injectable()
export class NotificationsService {
  constructor(
    private prisma: PrismaService,
    private pushAdapter: PushAdapterService,
  ) {}

  async notifyUser(params: {
    userId: string;
    type: 'BOOKING' | 'LEAVE' | 'CONFIRM_DEDUCT' | 'LOW_BALANCE' | 'PACKAGE_APPROVAL' | 'SYSTEM';
    title: string;
    content: string;
    relatedType?: string;
    relatedId?: string;
  }) {
    const pushed = await this.pushAdapter.sendPush(params.userId, params.title, params.content, {
      type: params.type,
      relatedId: params.relatedId,
    });
    return this.prisma.appNotification.create({
      data: {
        userId: params.userId,
        type: params.type,
        title: params.title,
        content: params.content,
        relatedType: params.relatedType,
        relatedId: params.relatedId,
        pushDispatched: pushed,
      },
    });
  }

  async notifyManagers(params: {
    type: 'BOOKING' | 'LEAVE' | 'CONFIRM_DEDUCT' | 'LOW_BALANCE' | 'PACKAGE_APPROVAL' | 'SYSTEM';
    title: string;
    content: string;
    relatedType?: string;
    relatedId?: string;
  }) {
    const managers = await this.prisma.user.findMany({
      where: { roles: { contains: 'MANAGER' }, isActive: true },
      select: { id: true },
    });
    for (const m of managers) {
      await this.notifyUser({ ...params, userId: m.id });
    }
  }

  async listMyNotifications(userId: string) {
    const [items, unreadCount] = await Promise.all([
      this.prisma.appNotification.findMany({
        where: { userId },
        orderBy: { createdAt: 'desc' },
        take: 60,
      }),
      this.prisma.appNotification.count({
        where: { userId, isRead: false },
      }),
    ]);
    return { unreadCount, items };
  }

  async markRead(userId: string, id: string) {
    await this.prisma.appNotification.updateMany({
      where: { id, userId },
      data: { isRead: true },
    });
    return { success: true };
  }

  async markAllRead(userId: string) {
    await this.prisma.appNotification.updateMany({
      where: { userId, isRead: false },
      data: { isRead: true },
    });
    return { success: true };
  }
}

@Controller('notifications')
export class NotificationsController {
  constructor(private service: NotificationsService) {}

  @Get()
  list(@CurrentUser() user: JwtUserPayload) {
    return this.service.listMyNotifications(user.userId);
  }

  @Patch(':id/read')
  markOne(@CurrentUser() user: JwtUserPayload, @Param('id') id: string) {
    return this.service.markRead(user.userId, id);
  }

  @Post('read-all')
  markAll(@CurrentUser() user: JwtUserPayload) {
    return this.service.markAllRead(user.userId);
  }
}

@Global()
@Module({
  controllers: [NotificationsController],
  providers: [PushAdapterService, NotificationsService],
  exports: [NotificationsService],
})
export class NotificationsModule {}
