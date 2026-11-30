import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../shared/mobile_ui.dart';
import '../../shared/responsive_scaffold.dart';

class ManagerWorkspace extends StatefulWidget {
  const ManagerWorkspace({super.key});

  @override
  State<ManagerWorkspace> createState() => _ManagerWorkspaceState();
}

class _ManagerWorkspaceState extends State<ManagerWorkspace> {
  final GlobalKey<_ManagerRiskAndPackagesTabState> _riskKey =
      GlobalKey<_ManagerRiskAndPackagesTabState>();
  final GlobalKey<_ManagerClassesTabState> _classesKey =
      GlobalKey<_ManagerClassesTabState>();
  int _pendingBadge = 0;

  @override
  void initState() {
    super.initState();
    _refreshBadge();
  }

  Future<void> _refreshBadge() async {
    try {
      final res = await ApiClient.instance.dio.get('/reports/dashboard');
      final ov = res.data['overview'] as Map? ?? {};
      if (mounted) {
        setState(() {
          _pendingBadge = ((ov['pendingApprovalsCount'] as num?)?.toInt() ?? 0) +
              ((ov['disputedCount'] as num?)?.toInt() ?? 0);
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveRoleScaffold(
      workspaceTitle: '馆长管理端',
      tabs: [
        NavTabItem(
          label: '经营',
          appBarTitle: '俱乐部经营总览',
          icon: Icons.insights_outlined,
          selectedIcon: Icons.insights_rounded,
          page: _ManagerCockpitTab(onChanged: _refreshBadge),
        ),
        NavTabItem(
          label: '风控',
          appBarTitle: '录课审批与课包',
          icon: Icons.verified_user_outlined,
          selectedIcon: Icons.verified_user_rounded,
          badgeCount: _pendingBadge,
          page: _ManagerRiskAndPackagesTab(key: _riskKey, onChanged: _refreshBadge),
          fab: FloatingActionButton.extended(
            onPressed: () => _riskKey.currentState?.openDirectEnrollSheet(),
            icon: const Icon(Icons.add_card_rounded),
            label: const Text('直接开卡'),
          ),
        ),
        NavTabItem(
          label: '班级',
          appBarTitle: '固定班与长训排课',
          icon: Icons.calendar_view_day_outlined,
          selectedIcon: Icons.calendar_view_day_rounded,
          page: _ManagerClassesTab(key: _classesKey),
          fab: FloatingActionButton.extended(
            onPressed: () => _classesKey.currentState?.openNewClassSheet(),
            icon: const Icon(Icons.group_add_rounded),
            label: const Text('新建班级'),
          ),
        ),
        const NavTabItem(
          label: '管店',
          appBarTitle: '团队与馆务配置',
          icon: Icons.storefront_outlined,
          selectedIcon: Icons.storefront_rounded,
          page: _ManagerStoreTab(),
        ),
      ],
    );
  }
}

class _ManagerCockpitTab extends StatefulWidget {
  final VoidCallback onChanged;
  const _ManagerCockpitTab({required this.onChanged});

  @override
  State<_ManagerCockpitTab> createState() => _ManagerCockpitTabState();
}

class _ManagerCockpitTabState extends State<_ManagerCockpitTab> {
  bool _loading = true;
  String? _venueId;
  List<Map<String, dynamic>> _venues = [];
  Map<String, dynamic>? _dashboard;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final [vRes, dRes] = await Future.wait([
        ApiClient.instance.dio.get('/venues'),
        ApiClient.instance.dio.get('/reports/dashboard', queryParameters: {
          if (_venueId != null) 'venueId': _venueId,
        }),
      ]);
      if (mounted) {
        setState(() {
          _venues = ((vRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _dashboard = Map<String, dynamic>.from(dRes.data as Map);
        });
      }
      widget.onChanged();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _scanAutoConfirm() async {
    try {
      final res = await ApiClient.instance.dio.post('/attendance/run-auto-confirm');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已扫描超 24h 待确认记录，自动结算 ${res.data['processed'] ?? 0} 笔'),
          ),
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 4, itemHeight: 108);
    final cs = Theme.of(context).colorScheme;
    final successColor = AppTheme.successColor(context);
    final ov = _dashboard != null
        ? Map<String, dynamic>.from(_dashboard!['overview'] as Map)
        : <String, dynamic>{};
    final lowList = _dashboard != null
        ? ((_dashboard!['lowBalancePackages'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : <Map<String, dynamic>>[];
    final venueBreakdown = _dashboard != null
        ? ((_dashboard!['venueBreakdown'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : <Map<String, dynamic>>[];
    final pendingRiskCount = ((ov['pendingApprovalsCount'] as num?)?.toInt() ?? 0) +
        ((ov['disputedCount'] as num?)?.toInt() ?? 0);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _venueFilterChip(null, '全部校区'),
                ..._venues.map(
                  (v) => _venueFilterChip(v['id'].toString(), v['name'].toString()),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppSurfaceCard(
            color: cs.primaryContainer.withValues(alpha: 0.45),
            borderColor: cs.primary.withValues(alpha: 0.3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '本月线下录课实收',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: cs.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '¥ ${ov['monthRevenue'] ?? 0}',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: cs.onSurface,
                              fontFeatures: AppTheme.tabularNums,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _scanAutoConfirm,
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('结算超24h'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '累计总实收 ¥${ov['totalRevenue'] ?? 0} · 在读学员 ${ov['studentsCount'] ?? 0} 人',
                  style: TextStyle(
                    fontSize: 13,
                    color: cs.onSurfaceVariant,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (ctx, constraints) {
              final cols = constraints.maxWidth >= 720 ? 4 : 2;
              const gap = 12.0;
              final itemWidth = (constraints.maxWidth - gap * (cols - 1)) / cols;
              final metrics = [
                _MetricItem(
                  label: '本月已消课',
                  value: '${ov['monthConfirmedLessons'] ?? 0} 节',
                  sub: '待家长确认 ${ov['pendingConfirmCount'] ?? 0} 节',
                  accent: successColor,
                  icon: Icons.task_alt_rounded,
                ),
                _MetricItem(
                  label: '预计教练提成',
                  value: '¥ ${ov['monthCoachPayroll'] ?? 0}',
                  sub: '按已确认消课核算',
                  accent: cs.tertiary,
                  icon: Icons.payments_outlined,
                ),
                _MetricItem(
                  label: '未消负债课时',
                  value: '${ov['remainingLiabilityLessons'] ?? 0} 节',
                  sub: '全馆待交付余课',
                  accent: cs.secondary,
                  icon: Icons.hourglass_top_rounded,
                ),
                _MetricItem(
                  label: '待办风控单据',
                  value: '$pendingRiskCount 项',
                  sub: '待审录课 ${ov['pendingApprovalsCount'] ?? 0} · 异议 ${ov['disputedCount'] ?? 0}',
                  accent: pendingRiskCount > 0 ? cs.error : cs.primary,
                  icon: Icons.verified_user_outlined,
                ),
              ];
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: metrics
                    .map(
                      (m) => SizedBox(
                        width: itemWidth,
                        child: _buildMetricCard(context, m),
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SectionHeading('各校区运营活跃度'),
          if (venueBreakdown.isEmpty)
            const AppSurfaceCard(
              child: MobileEmptyState(
                icon: Icons.pool_rounded,
                title: '暂无校区排课数据',
              ),
            )
          else
            ...venueBreakdown.map(
              (vb) => AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: cs.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.pool_rounded, color: cs.onPrimaryContainer, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vb['venueName']?.toString() ?? '',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '累计消课 ${vb['confirmedLessons']} 节 · 未来排课 ${vb['upcomingSessions']} 节',
                            style: TextStyle(
                              fontSize: 13,
                              color: cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          SectionHeading(
            '余课不足续费跟进',
            trailing: StatusBadge(
              label: '${lowList.length} 人',
              tone: lowList.isEmpty ? BadgeTone.neutral : BadgeTone.warning,
            ),
          ),
          if (lowList.isEmpty)
            const AppSurfaceCard(
              child: MobileEmptyState(
                icon: Icons.check_circle_outline_rounded,
                title: '全馆学员余课充足',
                subtitle: '当学员可用课时低于预警阈值时将自动汇总在此',
              ),
            )
          else
            ...lowList.map(
              (item) => AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item['studentName']} · ${item['templateName']}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '家长 ${item['guardianPhone']} · 主教练：${item['coachName']}',
                            style: TextStyle(
                              fontSize: 13,
                              color: cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    StatusBadge(
                      label: '剩 ${item['availableLessons']} 节',
                      tone: BadgeTone.warning,
                      icon: Icons.notification_important_outlined,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _venueFilterChip(String? id, String label) {
    final selected = _venueId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() => _venueId = id);
          _load();
        },
      ),
    );
  }

  Widget _buildMetricCard(BuildContext context, _MetricItem m) {
    final cs = Theme.of(context).colorScheme;
    return AppSurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  m.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(m.icon, size: 18, color: m.accent),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            m.value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: m.accent,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            m.sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: cs.onSurfaceVariant,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricItem {
  final String label;
  final String value;
  final String sub;
  final Color accent;
  final IconData icon;

  const _MetricItem({
    required this.label,
    required this.value,
    required this.sub,
    required this.accent,
    required this.icon,
  });
}

class _ManagerRiskAndPackagesTab extends StatefulWidget {
  final VoidCallback onChanged;
  const _ManagerRiskAndPackagesTab({super.key, required this.onChanged});

  @override
  State<_ManagerRiskAndPackagesTab> createState() =>
      _ManagerRiskAndPackagesTabState();
}

class _ManagerRiskAndPackagesTabState
    extends State<_ManagerRiskAndPackagesTab> {
  bool _loading = true;
  int _tabIdx = 0; // 0: 待我处理, 1: 有效课包
  List<Map<String, dynamic>> _packages = [];
  List<Map<String, dynamic>> _disputes = [];
  List<Map<String, dynamic>> _coaches = [];
  List<Map<String, dynamic>> _students = [];
  List<Map<String, dynamic>> _templates = [];
  List<Map<String, dynamic>> _venues = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final [pkgRes, dispRes, cRes, stRes, tplRes, vRes] = await Future.wait([
        ApiClient.instance.dio.get('/packages'),
        ApiClient.instance.dio.get(
          '/attendance',
          queryParameters: {'deductStatus': 'DISPUTED'},
        ),
        ApiClient.instance.dio.get('/users/coaches'),
        ApiClient.instance.dio.get('/users/students'),
        ApiClient.instance.dio.get('/packages/templates'),
        ApiClient.instance.dio.get('/venues'),
      ]);
      if (mounted) {
        setState(() {
          _packages = ((pkgRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _disputes = ((dispRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _coaches = ((cRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _students = ((stRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _templates = ((tplRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _venues = ((vRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
      widget.onChanged();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _approvePkg(String id, bool pass) async {
    try {
      if (pass) {
        await ApiClient.instance.dio.post('/packages/$id/approve');
      } else {
        await ApiClient.instance.dio.post(
          '/packages/$id/reject',
          data: {'reason': '财务收款核对未通过'},
        );
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e))),
        );
      }
    }
  }

  Future<void> _resolveDispute(String attId, bool sustain) async {
    try {
      await ApiClient.instance.dio.post('/attendance/$attId/resolve', data: {
        'sustainDeduct': sustain,
        'note': sustain ? '馆长核实考勤无误，维持扣课' : '馆长核实冲正退回1课时',
      });
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ApiClient.extractError(e))),
        );
      }
    }
  }

  Future<void> openDirectEnrollSheet() async {
    if (_students.isEmpty || _templates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先确认已有学员档案与课包模板')),
      );
      return;
    }
    String selStudentId = _students.first['id'].toString();
    Map<String, dynamic> selTpl = _templates.first;
    String? selCoachId =
        _coaches.isNotEmpty ? _coaches.first['id'].toString() : null;
    String? selVenueId =
        _venues.isNotEmpty ? _venues.first['id'].toString() : null;
    final lessonsCtrl = TextEditingController(text: '${selTpl['totalLessons']}');
    final amountCtrl = TextEditingController(text: '${selTpl['referencePrice']}');
    final noteCtrl = TextEditingController();

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '馆长直接开卡（免审即刻生效）',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: selStudentId,
              decoration: const InputDecoration(labelText: '选择学员'),
              items: _students
                  .map(
                    (s) => DropdownMenuItem(
                      value: s['id'].toString(),
                      child: Text('${s['name']} (${s['guardianPhone']})'),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setSt(() => selStudentId = v ?? selStudentId),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: selTpl['id'].toString(),
              decoration: const InputDecoration(labelText: '选择课包模板'),
              items: _templates
                  .map(
                    (t) => DropdownMenuItem(
                      value: t['id'].toString(),
                      child: Text(t['name'].toString()),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                final f = _templates.firstWhere((e) => e['id'] == v);
                setSt(() {
                  selTpl = f;
                  lessonsCtrl.text = '${f['totalLessons']}';
                  amountCtrl.text = '${f['referencePrice']}';
                });
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              value: selCoachId,
              decoration: const InputDecoration(labelText: '绑定主责教练'),
              items: _coaches
                  .map(
                    (c) => DropdownMenuItem<String?>(
                      value: c['id'].toString(),
                      child: Text(c['name'].toString()),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setSt(() => selCoachId = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: lessonsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '总课时'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '实收金额(¥)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: const InputDecoration(labelText: '收款备注'),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.dio.post('/packages/enroll', data: {
                    'studentId': selStudentId,
                    'templateId': selTpl['id'],
                    'primaryCoachId': selCoachId,
                    'venueId': selVenueId,
                    'totalLessons': int.tryParse(lessonsCtrl.text.trim()),
                    'paidAmount': double.tryParse(amountCtrl.text.trim()) ?? 0,
                    'paymentNote': noteCtrl.text.trim(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(ApiClient.extractError(e))),
                    );
                  }
                }
              },
              child: const Text('确认开卡'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _openPkgManageSheet(Map<String, dynamic> pkg) async {
    final deltaCtrl = TextEditingController(text: '0');
    final remarkCtrl = TextEditingController();
    String? primaryId = pkg['primaryCoachId']?.toString();
    String? subId = pkg['substituteCoachId']?.toString();

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '调课与改派教练 · ${pkg['student']?['name']}',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String?>(
              value: primaryId,
              decoration: const InputDecoration(labelText: '绑定主责教练'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('未绑定')),
                ..._coaches.map(
                  (c) => DropdownMenuItem<String?>(
                    value: c['id'].toString(),
                    child: Text(c['name'].toString()),
                  ),
                ),
              ],
              onChanged: (v) => setSt(() => primaryId = v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              value: subId,
              decoration: const InputDecoration(labelText: '授权临时代课教练（调休时可约）'),
              items: [
                const DropdownMenuItem<String?>(value: null, child: Text('无代课授权')),
                ..._coaches.map(
                  (c) => DropdownMenuItem<String?>(
                    value: c['id'].toString(),
                    child: Text(c['name'].toString()),
                  ),
                ),
              ],
              onChanged: (v) => setSt(() => subId = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: deltaCtrl,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(
                labelText: '增减课时数（正数赠课，负数扣减，0不改）',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: remarkCtrl,
              decoration: const InputDecoration(labelText: '审计流水备注'),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.dio.patch(
                    '/packages/${pkg['id']}/assign-coach',
                    data: {
                      'primaryCoachId': primaryId,
                      'substituteCoachId': subId,
                    },
                  );
                  final delta = int.tryParse(deltaCtrl.text.trim()) ?? 0;
                  if (delta != 0) {
                    await ApiClient.instance.dio.patch(
                      '/packages/${pkg['id']}/adjust',
                      data: {
                        'deltaLessons': delta,
                        'remark': remarkCtrl.text.trim(),
                      },
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(ApiClient.extractError(e))),
                    );
                  }
                }
              },
              child: const Text('保存变更'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 4, itemHeight: 112);
    final cs = Theme.of(context).colorScheme;
    final pendingList =
        _packages.where((p) => p['approvalStatus'] == 'PENDING_APPROVAL').toList();
    final approvedList =
        _packages.where((p) => p['approvalStatus'] == 'APPROVED').toList();
    final todoCount = pendingList.length + _disputes.length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
        children: [
          PillSegmentedBar(
            items: ['待我处理 ($todoCount)', '有效课包 (${approvedList.length})'],
            selectedIndex: _tabIdx,
            onChanged: (i) => setState(() => _tabIdx = i),
          ),
          const SizedBox(height: 14),
          if (_tabIdx == 0) ...[
            if (todoCount == 0)
              const AppSurfaceCard(
                child: MobileEmptyState(
                  icon: Icons.verified_rounded,
                  title: '暂无待审批单据',
                  subtitle: '所有教练录课申请与家长消课异议均已处理完毕',
                ),
              ),
            ...pendingList.map(
              (p) => AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 12),
                borderColor: cs.tertiary.withValues(alpha: 0.55),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const StatusBadge(
                          label: '教练录课待审',
                          tone: BadgeTone.info,
                          icon: Icons.receipt_long_rounded,
                        ),
                        const Spacer(),
                        Text(
                          '实收 ¥${p['paidAmount']}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: cs.primary,
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${p['student']?['name']} · ${p['template']?['name']} (${p['totalLessons']}节)',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '提报人：${p['createdBy']?['name'] ?? '-'} · 收款备注：${p['paymentNote'] ?? '无'}',
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _approvePkg(p['id'].toString(), false),
                            child: const Text('驳回'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton(
                            onPressed: () => _approvePkg(p['id'].toString(), true),
                            child: const Text('确认收款并开通'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            ..._disputes.map(
              (d) => AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 12),
                borderColor: cs.error.withValues(alpha: 0.55),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const StatusBadge(
                      label: '家长消课申诉',
                      tone: BadgeTone.error,
                      icon: Icons.gavel_rounded,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${d['student']?['name']} · ${d['session']?['title']}',
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '申诉原因：${d['disputeReason'] ?? '-'}',
                      style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _resolveDispute(d['id'].toString(), false),
                            child: const Text('退回课时'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _resolveDispute(d['id'].toString(), true),
                            child: const Text('维持扣课'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            if (approvedList.isEmpty)
              const AppSurfaceCard(
                child: MobileEmptyState(
                  icon: Icons.card_membership_rounded,
                  title: '暂无有效课包',
                ),
              )
            else
              ...approvedList.map((p) {
                final remain = (p['totalLessons'] as int) -
                    (p['consumedLessons'] as int) -
                    (p['pendingConfirmLessons'] as int);
                return AppSurfaceCard(
                  margin: const EdgeInsets.only(bottom: 12),
                  onTap: () => _openPkgManageSheet(p),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                StatusBadge(
                                  label: AppTheme.classTypeLabel(p['classType']?.toString()),
                                  tone: StatusBadge.forClassType(p['classType']?.toString()),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${p['student']?['name']} · ${p['template']?['name']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '主教练：${p['primaryCoach']?['name'] ?? '未绑定'} · 实收 ¥${p['paidAmount']}',
                              style: TextStyle(
                                fontSize: 13,
                                color: cs.onSurfaceVariant,
                                fontFeatures: AppTheme.tabularNums,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '余 $remain/${p['totalLessons']}',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: cs.primary,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '调课/改派',
                                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: cs.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}

class _ManagerClassesTab extends StatefulWidget {
  const _ManagerClassesTab({super.key});

  @override
  State<_ManagerClassesTab> createState() => _ManagerClassesTabState();
}

class _ManagerClassesTabState extends State<_ManagerClassesTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _venues = [];
  List<Map<String, dynamic>> _coaches = [];
  List<Map<String, dynamic>> _packages = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final [fcRes, vRes, cRes, pRes] = await Future.wait([
        ApiClient.instance.dio.get('/scheduling/fixed-classes'),
        ApiClient.instance.dio.get('/venues'),
        ApiClient.instance.dio.get('/users/coaches'),
        ApiClient.instance.dio.get(
          '/packages',
          queryParameters: {'approvalStatus': 'APPROVED'},
        ),
      ]);
      if (mounted) {
        setState(() {
          _classes = ((fcRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _venues = ((vRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _coaches = ((cRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _packages = ((pRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> openNewClassSheet() async {
    if (_venues.isEmpty || _coaches.isEmpty) return;
    final nameCtrl = TextEditingController();
    final ruleCtrl = TextEditingController(text: '每周三、六 18:30-20:00');
    String classType = 'LONG_TERM';
    String venueId = _venues.first['id'].toString();
    String coachId = _coaches.first['id'].toString();

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '新建小班 / 长训固定班',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PillSegmentedBar(
              items: const ['长训梯队', '精致小班'],
              selectedIndex: classType == 'LONG_TERM' ? 0 : 1,
              onChanged: (i) =>
                  setSt(() => classType = i == 0 ? 'LONG_TERM' : 'SMALL_GROUP'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: '班级名称 *'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: venueId,
              decoration: const InputDecoration(labelText: '授课泳馆'),
              items: _venues
                  .map(
                    (v) => DropdownMenuItem(
                      value: v['id'].toString(),
                      child: Text(v['name'].toString()),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setSt(() => venueId = v ?? venueId),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: coachId,
              decoration: const InputDecoration(labelText: '带班主教练'),
              items: _coaches
                  .map(
                    (c) => DropdownMenuItem(
                      value: c['id'].toString(),
                      child: Text(c['name'].toString()),
                    ),
                  )
                  .toList(),
              onChanged: (v) => setSt(() => coachId = v ?? coachId),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ruleCtrl,
              decoration: const InputDecoration(labelText: '常规时间说明'),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.dio.post('/scheduling/fixed-classes', data: {
                    'name': nameCtrl.text.trim(),
                    'classType': classType,
                    'venueId': venueId,
                    'coachId': coachId,
                    'scheduleRuleDesc': ruleCtrl.text.trim(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(ApiClient.extractError(e))),
                    );
                  }
                }
              },
              child: const Text('创建固定班'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _openAddMemberSheet(Map<String, dynamic> fc) async {
    final matching = _packages
        .where((p) => p['classType'] == fc['classType'] && p['status'] == 'ACTIVE')
        .toList();
    if (matching.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '暂无持有有效「${AppTheme.classTypeLabel(fc['classType']?.toString())}」课包的学员',
          ),
        ),
      );
      return;
    }
    await showAppBottomSheet(
      context: context,
      title: '拉入学员 · ${fc['name']}',
      child: Column(
        children: matching.map((p) {
          final cs = Theme.of(context).colorScheme;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(14),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                title: Text(
                  p['student']?['name']?.toString() ?? '',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  p['template']?['name']?.toString() ?? '',
                  style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                ),
                trailing: FilledButton.tonal(
                  onPressed: () async {
                    try {
                      await ApiClient.instance.dio.post(
                        '/scheduling/fixed-classes/${fc['id']}/members',
                        data: {
                          'studentId': p['studentId'],
                          'packageId': p['id'],
                        },
                      );
                      if (mounted) Navigator.pop(context);
                      await _load();
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(ApiClient.extractError(e))),
                        );
                      }
                    }
                  },
                  child: const Text('拉入'),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _openGenerateScheduleSheet(Map<String, dynamic> fc) async {
    final Set<int> weekdays = {3, 6};
    double startHour = 18.5;
    int weeks = 2;
    const labels = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];

    await showAppBottomSheet(
      context: context,
      title: '周期批量排课 · ${fc['name']}',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeading('选择每周固定上课日', topSpacing: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(7, (d) {
                final sel = weekdays.contains(d);
                return FilterChip(
                  label: Text(labels[d]),
                  selected: sel,
                  onSelected: (v) => setSt(() => v ? weekdays.add(d) : weekdays.remove(d)),
                );
              }),
            ),
            const SectionHeading('选择开课时间', topSpacing: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                {'h': 9.5, 't': '09:30'},
                {'h': 14.5, 't': '14:30'},
                {'h': 16.5, 't': '16:30'},
                {'h': 18.5, 't': '18:30'},
                {'h': 19.5, 't': '19:30'},
              ].map((it) {
                final sel = startHour == it['h'];
                return ChoiceChip(
                  label: Text(
                    it['t'] as String,
                    style: const TextStyle(fontFeatures: AppTheme.tabularNums),
                  ),
                  selected: sel,
                  onSelected: (_) => setSt(() => startHour = it['h'] as double),
                );
              }).toList(),
            ),
            const SectionHeading('生成周期长度', topSpacing: 18),
            PillSegmentedBar(
              items: const ['未来 2 周', '未来 4 周', '未来 8 周'],
              selectedIndex: weeks == 2 ? 0 : (weeks == 4 ? 1 : 2),
              onChanged: (i) => setSt(() => weeks = i == 0 ? 2 : (i == 1 ? 4 : 8)),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: weekdays.isEmpty
                  ? null
                  : () async {
                      try {
                        final startStr = DateFormat('yyyy-MM-dd')
                            .format(DateTime.now().add(const Duration(days: 1)));
                        final res = await ApiClient.instance.dio.post(
                          '/scheduling/fixed-classes/${fc['id']}/generate-sessions',
                          data: {
                            'startDate': startStr,
                            'weeks': weeks,
                            'weekdays': weekdays.toList(),
                            'startHour': startHour,
                            'durationMinutes': fc['classType'] == 'LONG_TERM' ? 90 : 60,
                          },
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('已自动生成 ${res.data['createdCount']} 节全班课表'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (ctx.mounted) {
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text(ApiClient.extractError(e))),
                          );
                        }
                      }
                    },
              icon: const Icon(Icons.bolt_rounded, size: 18),
              label: const Text('一键生成班级课表'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 3, itemHeight: 148);
    final cs = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _load,
      child: _classes.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                AppSurfaceCard(
                  child: MobileEmptyState(
                    icon: Icons.groups_2_outlined,
                    title: '暂未创建固定班级',
                    subtitle: '创建小班或长训梯队后可一键批量生成周期排课',
                    action: FilledButton.icon(
                      onPressed: openNewClassSheet,
                      icon: const Icon(Icons.group_add_rounded, size: 18),
                      label: const Text('新建班级'),
                    ),
                  ),
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
              itemCount: _classes.length,
              itemBuilder: (ctx, i) {
                final fc = _classes[i];
                final members = ((fc['members'] as List?) ?? [])
                    .map((e) => Map<String, dynamic>.from(e as Map))
                    .toList();
                final ruleDesc = fc['scheduleRuleDesc']?.toString() ?? '';

                return AppSurfaceCard(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusBadge(
                            label: AppTheme.classTypeLabel(fc['classType']?.toString()),
                            tone: StatusBadge.forClassType(fc['classType']?.toString()),
                          ),
                          const Spacer(),
                          Text(
                            '${members.length}/${fc['maxCapacity']} 人',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        fc['name']?.toString() ?? '',
                        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      IconMetaRow(
                        icon: Icons.place_outlined,
                        text:
                            '${fc['venue']?['name'] ?? '-'} · 主教练：${fc['coach']?['name'] ?? '-'}',
                      ),
                      if (ruleDesc.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        IconMetaRow(
                          icon: Icons.schedule_rounded,
                          text: ruleDesc,
                          color: cs.primary,
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (members.isEmpty)
                        Text(
                          '暂未拉入学员',
                          style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: members
                              .map(
                                (m) => InputChip(
                                  label: Text('${m['student']?['name']}'),
                                  onDeleted: () async {
                                    await ApiClient.instance.dio.delete(
                                      '/scheduling/fixed-classes/${fc['id']}/members/${m['studentId']}',
                                    );
                                    _load();
                                  },
                                ),
                              )
                              .toList(),
                        ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _openAddMemberSheet(fc),
                              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                              label: const Text('拉人进班'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => _openGenerateScheduleSheet(fc),
                              icon: const Icon(Icons.bolt_rounded, size: 18),
                              label: const Text('周期排课'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _ManagerStoreTab extends StatefulWidget {
  const _ManagerStoreTab();

  @override
  State<_ManagerStoreTab> createState() => _ManagerStoreTabState();
}

class _ManagerStoreTabState extends State<_ManagerStoreTab> {
  bool _loading = true;
  int _subIdx = 0; // 0: 教练绩效, 1: 校区与课包, 2: 四式技能树
  String _month = DateFormat('yyyy-MM').format(DateTime.now());
  List<Map<String, dynamic>> _payrollCoaches = [];
  List<Map<String, dynamic>> _venues = [];
  List<Map<String, dynamic>> _templates = [];
  List<Map<String, dynamic>> _skillCategories = [];
  Map<String, dynamic> _settings = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _shiftMonth(int delta) {
    final parts = _month.split('-').map(int.parse).toList();
    final next = DateTime(parts[0], parts[1] + delta, 1);
    setState(() => _month = DateFormat('yyyy-MM').format(next));
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final [payRes, vRes, tplRes, treeRes, setRes] = await Future.wait([
        ApiClient.instance.dio.get(
          '/reports/coach-payroll',
          queryParameters: {'month': _month},
        ),
        ApiClient.instance.dio.get('/venues'),
        ApiClient.instance.dio.get('/packages/templates'),
        ApiClient.instance.dio.get('/training/skill-tree'),
        ApiClient.instance.dio.get('/venues/settings'),
      ]);
      if (mounted) {
        setState(() {
          _payrollCoaches = ((payRes.data['coaches'] as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _venues = ((vRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _templates = ((tplRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _skillCategories = ((treeRes.data as List?) ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _settings = Map<String, dynamic>.from(setRes.data as Map);
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openAddCoachSheet() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final titleCtrl = TextEditingController(text: '高级游泳教练');
    bool isManagerAlso = false;

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '新增教练成员（初始密码 123456）',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: '教练姓名 *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: '手机号码 *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: '执教头衔'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('同时赋予馆长管理权限', style: TextStyle(fontSize: 14)),
              value: isManagerAlso,
              onChanged: (v) => setSt(() => isManagerAlso = v),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.dio.post('/users/coaches', data: {
                    'name': nameCtrl.text.trim(),
                    'phone': phoneCtrl.text.trim(),
                    'title': titleCtrl.text.trim(),
                    'isManagerAlso': isManagerAlso,
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(ApiClient.extractError(e))),
                    );
                  }
                }
              },
              child: const Text('确认添加'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _openRateSheet(Map<String, dynamic> coach) async {
    if (_templates.isEmpty) return;
    String tplId = _templates.first['id'].toString();
    final feeCtrl =
        TextEditingController(text: '${_templates.first['defaultCoachFee']}');

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '设置单节课时费 · ${coach['coachName']}',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: tplId,
              decoration: const InputDecoration(labelText: '课包类型'),
              items: _templates
                  .map(
                    (t) => DropdownMenuItem(
                      value: t['id'].toString(),
                      child: Text('${t['name']} (默认¥${t['defaultCoachFee']})'),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                final f = _templates.firstWhere((e) => e['id'] == v);
                setSt(() {
                  tplId = v ?? tplId;
                  feeCtrl.text = '${f['defaultCoachFee']}';
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: feeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '每确认消课 1 节提成(¥)'),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.dio.post(
                    '/users/coaches/${coach['coachId']}/fee-override',
                    data: {
                      'templateId': tplId,
                      'feePerLesson': double.tryParse(feeCtrl.text.trim()) ?? 100,
                    },
                  );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(ApiClient.extractError(e))),
                    );
                  }
                }
              },
              child: const Text('保存提成标准'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _openRulesSheet() async {
    final cancelCtrl =
        TextEditingController(text: '${_settings['freeCancelHours'] ?? 6}');
    final autoCtrl =
        TextEditingController(text: '${_settings['autoConfirmHours'] ?? 24}');
    final lowCtrl =
        TextEditingController(text: '${_settings['lowBalanceThreshold'] ?? 3}');

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '全局退改与预警规则',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: cancelCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '开课前免费取消/请假时限 (小时)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: autoCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '点名后超时自动确认消课 (小时)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: lowCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: '余课不足自动预警阈值 (节)'),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () async {
              await ApiClient.instance.dio.patch('/venues/settings', data: {
                'freeCancelHours': int.tryParse(cancelCtrl.text.trim()) ?? 6,
                'autoConfirmHours': int.tryParse(autoCtrl.text.trim()) ?? 24,
                'lowBalanceThreshold': int.tryParse(lowCtrl.text.trim()) ?? 3,
              });
              if (mounted) Navigator.pop(context, true);
            },
            child: const Text('保存全局规则'),
          ),
        ],
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _openNewVenueSheet() async {
    final nameCtrl = TextEditingController();
    final addrCtrl = TextEditingController();
    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '新增泳馆校区',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: '校区名称 *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: addrCtrl,
            decoration: const InputDecoration(labelText: '详细地址 *'),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () async {
              await ApiClient.instance.dio.post('/venues', data: {
                'name': nameCtrl.text.trim(),
                'address': addrCtrl.text.trim(),
              });
              if (mounted) Navigator.pop(context, true);
            },
            child: const Text('确认添加'),
          ),
        ],
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _openNewTemplateSheet() async {
    final nameCtrl = TextEditingController();
    final lessonsCtrl = TextEditingController(text: '10');
    final priceCtrl = TextEditingController(text: '2600');
    final feeCtrl = TextEditingController(text: '110');
    String classType = 'ONE_ON_ONE';

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '新增课包模板',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PillSegmentedBar(
              items: const ['1对1私教', '精致小班', '长训梯队'],
              selectedIndex: classType == 'ONE_ON_ONE'
                  ? 0
                  : (classType == 'SMALL_GROUP' ? 1 : 2),
              onChanged: (i) => setSt(() => classType = i == 0
                  ? 'ONE_ON_ONE'
                  : (i == 1 ? 'SMALL_GROUP' : 'LONG_TERM')),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: '课包名称 *'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: lessonsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '标准节数'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '参考售价(¥)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: feeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: '默认教练单节提成(¥)'),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () async {
                await ApiClient.instance.dio.post('/packages/templates', data: {
                  'name': nameCtrl.text.trim(),
                  'classType': classType,
                  'totalLessons': int.tryParse(lessonsCtrl.text.trim()) ?? 10,
                  'referencePrice':
                      double.tryParse(priceCtrl.text.trim()) ?? 2000,
                  'defaultCoachFee': double.tryParse(feeCtrl.text.trim()) ?? 100,
                });
                if (ctx.mounted) Navigator.pop(ctx, true);
              },
              child: const Text('创建模板'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _openNewSkillSheet(Map<String, dynamic> cat) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '添加技能节点 · ${cat['name']}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: '考核节点名称 *'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: descCtrl,
            decoration: const InputDecoration(labelText: '达标动作描述'),
          ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () async {
              await ApiClient.instance.dio.post('/training/nodes', data: {
                'categoryId': cat['id'],
                'name': nameCtrl.text.trim(),
                'description': descCtrl.text.trim(),
              });
              if (mounted) Navigator.pop(context, true);
            },
            child: const Text('保存节点'),
          ),
        ],
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 4, itemHeight: 108);
    final cs = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          PillSegmentedBar(
            items: const ['教练绩效', '校区与课包', '技能树配置'],
            selectedIndex: _subIdx,
            onChanged: (i) => setState(() => _subIdx = i),
          ),
          const SizedBox(height: 14),
          AppSurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            onTap: _openRulesSheet,
            child: Row(
              children: [
                Icon(Icons.tune_rounded, size: 20, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '退改免责 ${_settings['freeCancelHours'] ?? 6}h · 自动确认 ${_settings['autoConfirmHours'] ?? 24}h · 余课预警 ${_settings['lowBalanceThreshold'] ?? 3}节',
                    style: TextStyle(
                      fontSize: 13,
                      color: cs.onSurfaceVariant,
                      fontFeatures: AppTheme.tabularNums,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: cs.onSurfaceVariant),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_subIdx == 0) ...[
            Row(
              children: [
                IconButton(
                  tooltip: '上个月',
                  onPressed: () => _shiftMonth(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text(
                  _month,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
                IconButton(
                  tooltip: '下个月',
                  onPressed: () => _shiftMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: _openAddCoachSheet,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                  label: const Text('新增教练'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._payrollCoaches.map(
              (c) => AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 12),
                onTap: () => _openRateSheet(c),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: cs.primaryContainer,
                          child: Text(
                            (c['coachName']?.toString() ?? '教').substring(0, 1),
                            style: TextStyle(
                              color: cs.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c['coachName']?.toString() ?? '',
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${c['title']} · ${c['venueName']}',
                                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '¥${c['confirmedFeeTotal']}',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: cs.primary,
                                fontFeatures: AppTheme.tabularNums,
                              ),
                            ),
                            Text(
                              '已确认课时费',
                              style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '1对1 ${c['oneOnOneConfirmed']}节 · 小班 ${c['smallGroupConfirmed']}节 · 长训 ${c['longTermConfirmed']}节',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ),
                        Text(
                          '提成标准',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 16, color: cs.primary),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ] else if (_subIdx == 1) ...[
            SectionHeading(
              '泳馆校区',
              topSpacing: 4,
              trailing: TextButton.icon(
                onPressed: _openNewVenueSheet,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('新增校区'),
              ),
            ),
            ..._venues.map(
              (v) => AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v['name']?.toString() ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    IconMetaRow(
                      icon: Icons.place_outlined,
                      text:
                          '${v['address']} · ${v['laneCount']}条泳道 (${v['openTime']}–${v['closeTime']})',
                    ),
                  ],
                ),
              ),
            ),
            SectionHeading(
              '课包产品模板',
              trailing: TextButton.icon(
                onPressed: _openNewTemplateSheet,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('新增模板'),
              ),
            ),
            ..._templates.map(
              (t) => AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              StatusBadge(
                                label: AppTheme.classTypeLabel(t['classType']?.toString()),
                                tone: StatusBadge.forClassType(t['classType']?.toString()),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t['name']?.toString() ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${t['totalLessons']}节 · 默认提成 ¥${t['defaultCoachFee']}/节',
                            style: TextStyle(
                              fontSize: 13,
                              color: cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '¥${t['referencePrice']}',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: cs.primary,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            ..._skillCategories.map((cat) {
              final nodes = ((cat['nodes'] as List?) ?? [])
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList();
              return AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${cat['name']} (${nodes.length}项)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _openNewSkillSheet(cat),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('添加节点'),
                        ),
                      ],
                    ),
                    ...nodes.map(
                      (n) => Row(
                        children: [
                          Icon(Icons.check_circle_outline_rounded, size: 17, color: cs.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              n['name']?.toString() ?? '',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          IconButton(
                            tooltip: '删除节点',
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 20,
                              color: cs.onSurfaceVariant,
                            ),
                            onPressed: () async {
                              await ApiClient.instance.dio
                                  .delete('/training/nodes/${n['id']}');
                              _load();
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
