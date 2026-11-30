import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/theme.dart';
import '../../shared/mobile_ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  int _modeIndex = 0;
  final _phoneCtrl = TextEditingController(text: '13800000001');
  final _pwdCtrl = TextEditingController(text: '123456');
  final _codeCtrl = TextEditingController();
  String? _smsHint;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _pwdCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendSms() async {
    try {
      final res = await ApiClient.instance.dio.post(
        '/auth/sms/send',
        data: {'phone': _phoneCtrl.text.trim()},
      );
      final demoCode = res.data['demoCode']?.toString();
      setState(() {
        _smsHint = res.data['message']?.toString();
        if (demoCode != null && _codeCtrl.text.isEmpty) {
          _codeCtrl.text = demoCode;
        }
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(ApiClient.extractError(e))),
      );
    }
  }

  Future<void> _submit() async {
    final auth = AuthController.instance;
    try {
      int claimed = 0;
      if (_modeIndex == 1) {
        claimed = await auth.loginWithSms(
          _phoneCtrl.text.trim(),
          _codeCtrl.text.trim(),
        );
      } else {
        claimed = await auth.loginWithPassword(
          _phoneCtrl.text.trim(),
          _pwdCtrl.text,
        );
      }
      if (claimed > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已自动关联名下 $claimed 位学员档案与有效课包')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e))),
        );
      }
    }
  }

  void _quickSelect(String phone, {bool sms = false}) {
    setState(() {
      _phoneCtrl.text = phone;
      _modeIndex = sms ? 1 : 0;
      if (sms) {
        _codeCtrl.text = '888888';
      } else {
        _pwdCtrl.text = '123456';
      }
    });
  }

  void _openApiSheet() {
    final ctrl = TextEditingController(text: ApiClient.instance.baseUrl);
    showAppBottomSheet(
      context: context,
      title: '后端服务连接地址',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(
                labelText: 'API 地址',
                prefixIcon: Icon(Icons.dns_outlined),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('真机 Wi-Fi (192.168.101.155)'),
                  selected: ctrl.text == 'http://192.168.101.155:3000/api',
                  onSelected: (_) => setSt(() => ctrl.text = 'http://192.168.101.155:3000/api'),
                ),
                ChoiceChip(
                  label: const Text('模拟器 (10.0.2.2)'),
                  selected: ctrl.text == 'http://10.0.2.2:3000/api',
                  onSelected: (_) => setSt(() => ctrl.text = 'http://10.0.2.2:3000/api'),
                ),
                ChoiceChip(
                  label: const Text('本机 (localhost)'),
                  selected: ctrl.text == 'http://localhost:3000/api',
                  onSelected: (_) => setSt(() => ctrl.text = 'http://localhost:3000/api'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '手机真机测试请确保与运行后端的电脑连接同一局域网 Wi-Fi。',
              style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () async {
                await ApiClient.instance.setBaseUrl(ctrl.text);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('保存设置'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthController.instance;
    final cs = Theme.of(context).colorScheme;
    final demoRoles = [
      {'name': '林馆长', 'sub': '馆长+教练', 'phone': '13800000001', 'icon': Icons.insights_rounded, 'sms': false},
      {'name': '陈教练', 'sub': '1对1启蒙', 'phone': '13800000002', 'icon': Icons.sports_rounded, 'sms': false},
      {'name': '周教练', 'sub': '长训梯队', 'phone': '13800000003', 'icon': Icons.timer_outlined, 'sms': false},
      {'name': '张妈妈', 'sub': '二胎家庭', 'phone': '13900000001', 'icon': Icons.family_restroom_rounded, 'sms': false},
      {'name': '王爸爸', 'sub': '新号认领', 'phone': '13900000002', 'icon': Icons.person_add_alt_1_rounded, 'sms': true},
    ];

    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          actions: [
            TextButton.icon(
              onPressed: _openApiSheet,
              icon: const Icon(Icons.dns_outlined, size: 18),
              label: const Text('线路配置'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: cs.primary,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.pool_rounded, color: cs.onPrimary, size: 28),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '青橙私教',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: cs.onSurface,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '游泳俱乐部约课消课与四式成长档案',
                                style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    PillSegmentedBar(
                      items: const ['密码登录', '短信验证码登录'],
                      selectedIndex: _modeIndex,
                      onChanged: (i) => setState(() => _modeIndex = i),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                      decoration: const InputDecoration(
                        labelText: '手机号码',
                        prefixIcon: Icon(Icons.phone_iphone_rounded),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_modeIndex == 0)
                      TextField(
                        controller: _pwdCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: '登录密码',
                          prefixIcon: Icon(Icons.lock_outline_rounded),
                        ),
                      )
                    else ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _codeCtrl,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                fontFeatures: AppTheme.tabularNums,
                              ),
                              decoration: const InputDecoration(
                                labelText: '6 位验证码',
                                prefixIcon: Icon(Icons.verified_user_outlined),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            onPressed: _sendSms,
                            child: const Text('获取验证码'),
                          ),
                        ],
                      ),
                      if (_smsHint != null) ...[
                        const SizedBox(height: 8),
                        Text(_smsHint!, style: TextStyle(fontSize: 12.5, color: cs.primary)),
                      ],
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: auth.loading ? null : _submit,
                      child: auth.loading
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: cs.onPrimary),
                            )
                          : const Text('登录进入工作台'),
                    ),
                    const SectionHeading('演示账号快速填入', topSpacing: 32),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: demoRoles.map((item) {
                          final selected = _phoneCtrl.text == item['phone'];
                          return Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Material(
                              color: selected ? cs.primaryContainer : cs.surfaceContainerLow,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.6),
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _quickSelect(item['phone'] as String, sms: item['sms'] as bool),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minWidth: 84, minHeight: 82),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          item['icon'] as IconData,
                                          size: 22,
                                          color: selected ? cs.onPrimaryContainer : cs.primary,
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          item['name'] as String,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: selected ? cs.onPrimaryContainer : cs.onSurface,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item['sub'] as String,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
