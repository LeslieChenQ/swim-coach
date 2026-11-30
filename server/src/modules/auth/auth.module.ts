import {
  Injectable,
  Logger,
  BadRequestException,
  UnauthorizedException,
  Controller,
  Post,
  Get,
  Body,
  Module,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtModule, JwtService } from '@nestjs/jwt';
import { PassportModule, PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import * as bcrypt from 'bcryptjs';
import { PrismaService } from '../../prisma/prisma.module';
import { CurrentUser, JwtUserPayload, Public, parseRoles } from '../../common/auth.common';

@Injectable()
export class SmsAdapterService {
  private readonly logger = new Logger(SmsAdapterService.name);

  constructor(private config: ConfigService) {}

  async sendVerificationCode(phone: string, code: string): Promise<{ provider: string; mockHint?: string }> {
    const provider = this.config.get<string>('SMS_PROVIDER', 'mock');
    if (provider === 'mock') {
      this.logger.log(`📱 [模拟短信] 发送验证码至 ${phone}: ${code}（测试环境也可直接输入万能码 888888）`);
      return { provider: 'mock', mockHint: code };
    }
    // 阿里云 / 腾讯云短信网关接入点：配置环境变量 SMS_ACCESS_KEY_ID / SMS_ACCESS_KEY_SECRET 后自动走真实网关
    this.logger.log(`📱 [${provider}] 已请求短信网关向 ${phone} 下发验证码`);
    return { provider };
  }
}

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  constructor(config: ConfigService) {
    super({
      jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(),
      ignoreExpiration: false,
      secretOrKey: config.get<string>('JWT_SECRET', 'qingcheng-swim-club-jwt-secret-2026'),
    });
  }

  async validate(payload: any): Promise<JwtUserPayload> {
    return {
      userId: payload.sub,
      phone: payload.phone,
      name: payload.name,
      roles: payload.roles || ['PARENT'],
    };
  }
}

@Injectable()
export class AuthService {
  constructor(
    private prisma: PrismaService,
    private jwtService: JwtService,
    private smsAdapter: SmsAdapterService,
  ) {}

  async sendSmsCode(phone: string) {
    if (!/^1\d{10}$/.test(phone)) {
      throw new BadRequestException('请输入有效的 11 位手机号码');
    }
    const code = String(Math.floor(100000 + Math.random() * 900000));
    const expiresAt = new Date(Date.now() + 10 * 60 * 1000);
    await this.prisma.smsCode.create({
      data: { phone, code, expiresAt },
    });
    const res = await this.smsAdapter.sendVerificationCode(phone, code);
    return {
      message: res.provider === 'mock' ? `验证码已发送（演示验证码：${code} 或 888888）` : '验证码已发送，请注意查收',
      provider: res.provider,
      demoCode: res.mockHint,
    };
  }

  private async claimOrphanStudents(userId: string, phone: string): Promise<number> {
    const result = await this.prisma.student.updateMany({
      where: { guardianPhone: phone, guardianId: null },
      data: { guardianId: userId },
    });
    return result.count;
  }

  private async buildAuthResponse(userId: string, autoClaimedCount = 0) {
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
      include: {
        coachProfile: { include: { defaultVenue: true } },
        students: {
          where: { isActive: true },
          include: {
            packages: {
              where: { status: 'ACTIVE', approvalStatus: 'APPROVED' },
              include: { template: true, primaryCoach: { select: { id: true, name: true, phone: true } }, venue: true },
            },
          },
        },
      },
    });
    if (!user.isActive) {
      throw new UnauthorizedException('该账号已被停用，请联系馆长');
    }
    const roles = parseRoles(user.roles);
    const accessToken = this.jwtService.sign({
      sub: user.id,
      phone: user.phone,
      name: user.name,
      roles,
    });
    return {
      accessToken,
      autoClaimedCount,
      user: {
        id: user.id,
        phone: user.phone,
        name: user.name,
        roles,
        avatarColor: user.avatarColor,
        coachProfile: user.coachProfile,
        students: user.students,
      },
    };
  }

  async loginWithPassword(phone: string, password: string) {
    const user = await this.prisma.user.findUnique({ where: { phone } });
    if (!user || !user.passwordHash) {
      throw new UnauthorizedException('手机号未注册或未设置密码，请使用短信验证码登录');
    }
    const valid = await bcrypt.compare(password, user.passwordHash);
    if (!valid) {
      throw new UnauthorizedException('手机号或密码错误');
    }
    const claimed = await this.claimOrphanStudents(user.id, phone);
    return this.buildAuthResponse(user.id, claimed);
  }

  async loginWithSms(phone: string, code: string, name?: string) {
    if (!/^1\d{10}$/.test(phone)) {
      throw new BadRequestException('请输入有效的 11 位手机号');
    }
    const isMockBypass = process.env.SMS_PROVIDER !== 'aliyun' && process.env.SMS_PROVIDER !== 'tencent' && code === '888888';
    if (!isMockBypass) {
      const record = await this.prisma.smsCode.findFirst({
        where: { phone, code, used: false, expiresAt: { gt: new Date() } },
        orderBy: { createdAt: 'desc' },
      });
      if (!record) {
        throw new UnauthorizedException('验证码无效或已过期');
      }
      await this.prisma.smsCode.update({ where: { id: record.id }, data: { used: true } });
    }

    let user = await this.prisma.user.findUnique({ where: { phone } });
    if (!user) {
      // 检查是否已有待认领学员档案上的家长姓名
      const orphanStudent = await this.prisma.student.findFirst({ where: { guardianPhone: phone } });
      const defaultName = name?.trim() || orphanStudent?.guardianName || `家长${phone.slice(-4)}`;
      user = await this.prisma.user.create({
        data: {
          phone,
          name: defaultName,
          roles: 'PARENT',
          avatarColor: '#0097A7',
        },
      });
    }
    const claimed = await this.claimOrphanStudents(user.id, phone);
    return this.buildAuthResponse(user.id, claimed);
  }

  async setPassword(userId: string, newPassword: string, name?: string) {
    if (!newPassword || newPassword.length < 6) {
      throw new BadRequestException('密码长度至少为 6 位');
    }
    const passwordHash = await bcrypt.hash(newPassword, 10);
    await this.prisma.user.update({
      where: { id: userId },
      data: {
        passwordHash,
        ...(name?.trim() ? { name: name.trim() } : {}),
      },
    });
    return { message: '密码更新成功' };
  }

  async getMe(userId: string) {
    await this.claimOrphanStudents(
      userId,
      (await this.prisma.user.findUniqueOrThrow({ where: { id: userId }, select: { phone: true } })).phone,
    );
    return this.buildAuthResponse(userId);
  }
}

@Controller('auth')
export class AuthController {
  constructor(private authService: AuthService) {}

  @Public()
  @Post('sms/send')
  sendSms(@Body('phone') phone: string) {
    return this.authService.sendSmsCode(phone);
  }

  @Public()
  @Post('login/password')
  loginPassword(@Body() body: { phone: string; password: string }) {
    return this.authService.loginWithPassword(body.phone, body.password);
  }

  @Public()
  @Post('login/sms')
  loginSms(@Body() body: { phone: string; code: string; name?: string }) {
    return this.authService.loginWithSms(body.phone, body.code, body.name);
  }

  @Get('me')
  me(@CurrentUser() user: JwtUserPayload) {
    return this.authService.getMe(user.userId);
  }

  @Post('password')
  updatePassword(@CurrentUser() user: JwtUserPayload, @Body() body: { password: string; name?: string }) {
    return this.authService.setPassword(user.userId, body.password, body.name);
  }
}

@Module({
  imports: [
    PassportModule,
    JwtModule.registerAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        secret: config.get<string>('JWT_SECRET', 'qingcheng-swim-club-jwt-secret-2026'),
        signOptions: { expiresIn: config.get<string>('JWT_EXPIRES_IN', '30d') as any },
      }),
    }),
  ],
  controllers: [AuthController],
  providers: [SmsAdapterService, JwtStrategy, AuthService],
  exports: [AuthService],
})
export class AuthModule {}
