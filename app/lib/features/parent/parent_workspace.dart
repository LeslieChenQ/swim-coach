import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/api_client.dart';
import '../../core/auth_provider.dart';
import '../../core/theme.dart';
import '../../shared/mobile_ui.dart';
import '../../shared/responsive_scaffold.dart';
import '../../shared/swim_timing_chart.dart';

class ParentWorkspace extends StatefulWidget {
  const ParentWorkspace({super.key});

  @override
  State<ParentWorkspace> createState() => _ParentWorkspaceState();
}

class _ParentWorkspaceState extends State<ParentWorkspace> {
  Future<void> _openAddChildSheet() async {
    final nameCtrl = TextEditingController();
    final birthCtrl = TextEditingController(text: '2018-06-01');
    final healthCtrl = TextEditingController();
    String gender = 'M';
    String level = '零基础';

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '添加家庭学员档案',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: '学员姓名 *',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 14),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'M', label: Text('男学员'), icon: Icon(Icons.male_rounded, size: 18)),
                ButtonSegment(value: 'F', label: Text('女学员'), icon: Icon(Icons.female_rounded, size: 18)),
              ],
              selected: {gender},
              onSelectionChanged: (s) => setSt(() => gender = s.first),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: birthCtrl,
              style: const TextStyle(fontFeatures: AppTheme.tabularNums),
              decoration: const InputDecoration(
                labelText: '出生日期 (YYYY-MM-DD)',
                prefixIcon: Icon(Icons.cake_outlined),
              ),
            ),
            const SectionHeading('当前水性阶段', topSpacing: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['零基础', '怕水启蒙', '熟悉水性', '蛙泳进阶', '蛙自掌握', '四式长训队']
                  .map(
                    (lv) => ChoiceChip(
                      label: Text(lv),
                      selected: level == lv,
                      onSelected: (_) => setSt(() => level = lv),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: healthCtrl,
              decoration: const InputDecoration(labelText: '健康或教学备注（如鼻炎、易呛水等，选填）'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.dio.post('/users/students', data: {
                    'name': nameCtrl.text.trim(),
                    'gender': gender,
                    'birthDate': birthCtrl.text.trim(),
                    'levelTag': level,
                    'healthNotes': healthCtrl.text.trim(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
                }
              },
              child: const Text('保存学员档案'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await AuthController.instance.refreshProfile();
    }
  }

  Widget _buildChildSelector(BuildContext context, AuthController auth) {
    final students = auth.students;
    final current = auth.currentStudent;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ...students.map((s) {
            final selected = s['id'] == current?['id'];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                avatar: Icon(
                  s['gender'] == 'F' ? Icons.face_3_rounded : Icons.face_6_rounded,
                  size: 18,
                ),
                label: Text('${s['name']} · ${s['levelTag'] ?? ''}'),
                selected: selected,
                onSelected: (_) => auth.selectStudent(s['id'].toString()),
              ),
            );
          }),
          ActionChip(
            avatar: const Icon(Icons.add_rounded, size: 18),
            label: const Text('添加学员'),
            onPressed: _openAddChildSheet,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthController.instance;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final current = auth.currentStudent;
        final childBar = _buildChildSelector(context, auth);

        if (current == null) {
          return ResponsiveRoleScaffold(
            workspaceTitle: '家长学员端',
            tabs: [
              NavTabItem(
                label: '学员档案',
                icon: Icons.person_outline_rounded,
                selectedIcon: Icons.person_rounded,
                page: Center(
                  child: MobileEmptyState(
                    icon: Icons.pool_rounded,
                    title: '暂未关联学员档案',
                    subtitle: '点击下方按钮创建档案，或由教练使用您的手机号建档发课后自动认领',
                    action: FilledButton.icon(
                      onPressed: _openAddChildSheet,
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: const Text('添加学员档案'),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final sid = current['id'].toString();
        return ResponsiveRoleScaffold(
          workspaceTitle: '家长学员端',
          headerBottom: childBar,
          tabs: [
            NavTabItem(
              label: '日程',
              appBarTitle: '游泳日程',
              icon: Icons.calendar_today_outlined,
              selectedIcon: Icons.calendar_today_rounded,
              page: _ParentScheduleTab(key: ValueKey('p_sch_$sid'), student: current),
            ),
            NavTabItem(
              label: '约课',
              appBarTitle: '1对1 自助约课',
              icon: Icons.event_available_outlined,
              selectedIcon: Icons.event_available_rounded,
              page: _ParentBookTab(key: ValueKey('p_book_$sid'), student: current),
            ),
            NavTabItem(
              label: '成长',
              appBarTitle: '游泳成长档案',
              icon: Icons.workspace_premium_outlined,
              selectedIcon: Icons.workspace_premium_rounded,
              page: _ParentGrowthTab(key: ValueKey('p_grow_$sid'), student: current),
            ),
            NavTabItem(
              label: '课包',
              appBarTitle: '课时卡包与流水',
              icon: Icons.credit_card_outlined,
              selectedIcon: Icons.credit_card_rounded,
              page: _ParentWalletTab(key: ValueKey('p_pkg_$sid'), student: current),
            ),
          ],
        );
      },
    );
  }
}

class _ParentScheduleTab extends StatefulWidget {
  final Map<String, dynamic> student;
  const _ParentScheduleTab({super.key, required this.student});

  @override
  State<_ParentScheduleTab> createState() => _ParentScheduleTabState();
}

class _ParentScheduleTabState extends State<_ParentScheduleTab> {
  bool _loading = true;
  int _tabIdx = 0;
  List<Map<String, dynamic>> _pendingConfirms = [];
  List<Map<String, dynamic>> _sessions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final sid = widget.student['id'];
      final [attRes, sesRes] = await Future.wait([
        ApiClient.instance.dio.get('/attendance', queryParameters: {'studentId': sid, 'deductStatus': 'PENDING_CONFIRM'}),
        ApiClient.instance.dio.get('/scheduling/sessions', queryParameters: {'studentId': sid, 'roleView': 'PARENT'}),
      ]);
      setState(() {
        _pendingConfirms = ((attRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _sessions = ((sesRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _confirmDeduct(String attId) async {
    try {
      await ApiClient.instance.dio.post('/attendance/$attId/confirm');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('已确认消课')));
      await AuthController.instance.refreshProfile();
      await _load();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
    }
  }

  Future<void> _openDisputeSheet(String attId) async {
    final ctrl = TextEditingController();
    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '发起消课申诉',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '提交后将暂停 24 小时自动扣课，由馆长核实考勤记录后处理。',
            style: TextStyle(fontSize: 13.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: ctrl,
            maxLines: 3,
            decoration: const InputDecoration(hintText: '请简述疑问说明（例如当天已提前请假未出勤）'),
          ),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('提交申诉')),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ApiClient.instance.dio.post('/attendance/$attId/dispute', data: {'reason': ctrl.text.trim()});
        await _load();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  Future<void> _openLeaveSheet(String attId) async {
    final ctrl = TextEditingController();
    final cs = Theme.of(context).colorScheme;
    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '请假 / 取消预约',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: cs.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '距开课满 6 小时可免费取消不扣课时；不足 6 小时将提交给教练审批。',
                    style: TextStyle(fontSize: 13, color: cs.onPrimaryContainer, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(controller: ctrl, decoration: const InputDecoration(labelText: '请假事由（选填）')),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('确认提交')),
        ],
      ),
    );
    if (ok == true) {
      try {
        final res = await ApiClient.instance.dio.post('/attendance/$attId/leave', data: {'reason': ctrl.text.trim()});
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.data['message']?.toString() ?? '已提交')));
        }
        await _load();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 4, itemHeight: 108);

    final cs = Theme.of(context).colorScheme;
    final upcoming = _sessions.where((s) => s['status'] == 'SCHEDULED').toList();
    final past = _sessions.where((s) => s['status'] != 'SCHEDULED').toList().reversed.toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          ..._pendingConfirms.map((att) {
            final session = att['session'] as Map? ?? {};
            final timings = (att['timings'] as List?) ?? [];
            List<dynamic> skills = [];
            if (att['skillUpdatesJson'] != null) {
              try {
                skills = jsonDecode(att['skillUpdatesJson'].toString()) as List;
              } catch (_) {}
            }
            return AppSurfaceCard(
              margin: const EdgeInsets.only(bottom: 16),
              borderColor: cs.secondary.withValues(alpha: 0.65),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const StatusBadge(
                        label: '待确认消课 · 扣 1 节',
                        tone: BadgeTone.warning,
                        icon: Icons.pending_actions_rounded,
                      ),
                      const Spacer(),
                      Text(
                        AppTheme.formatDateShort(session['startTime']),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.onSurfaceVariant,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    session['title']?.toString() ?? '',
                    style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      StatusBadge(
                        label: '游程 ${att['distanceMeters'] ?? 0}m',
                        tone: BadgeTone.primary,
                        icon: Icons.waves_rounded,
                      ),
                      ...timings.map(
                        (t) => StatusBadge(
                          label: '${t['distanceMeters']}m${AppTheme.strokeLabel(t['stroke']?.toString())} ${t['durationSeconds']}s',
                          tone: BadgeTone.info,
                          icon: Icons.timer_outlined,
                        ),
                      ),
                      ...skills.map(
                        (sk) => StatusBadge(
                          label: '${sk['nodeName']}',
                          tone: BadgeTone.success,
                          icon: Icons.verified_rounded,
                        ),
                      ),
                    ],
                  ),
                  if ((att['coachComment']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      '${session['coach']?['name'] ?? '教练'}点评：${att['coachComment']}',
                      style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant, height: 1.45),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openDisputeSheet(att['id'].toString()),
                          child: const Text('存疑申诉'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => _confirmDeduct(att['id'].toString()),
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('确认消课'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          PillSegmentedBar(
            items: ['待上课程 (${upcoming.length})', '历史记录 (${past.length})'],
            selectedIndex: _tabIdx,
            onChanged: (i) => setState(() => _tabIdx = i),
          ),
          const SizedBox(height: 14),
          if (_tabIdx == 0)
            if (upcoming.isEmpty)
              const MobileEmptyState(
                icon: Icons.event_available_rounded,
                title: '近期暂无待上课程',
                subtitle: '切换至底部「约课」可预约专属教练开放的空闲时段',
              )
            else
              ...upcoming.map((s) => _buildSessionCard(context, s, isUpcoming: true))
          else if (past.isEmpty)
            const MobileEmptyState(icon: Icons.history_rounded, title: '暂无历史完结课程')
          else
            ...past.take(20).map((s) => _buildSessionCard(context, s, isUpcoming: false)),
        ],
      ),
    );
  }

  Widget _buildSessionCard(BuildContext context, Map<String, dynamic> s, {required bool isUpcoming}) {
    final cs = Theme.of(context).colorScheme;
    final atts = (s['attendances'] as List?) ?? [];
    final myAtt = atts.firstWhere(
      (a) => a['studentId'] == widget.student['id'],
      orElse: () => atts.isNotEmpty ? atts.first : <String, dynamic>{},
    );
    final attStatus = myAtt['attendanceStatus']?.toString() ?? 'BOOKED';
    final startDt = DateTime.tryParse(s['startTime']?.toString() ?? '')?.toLocal();
    final endDt = DateTime.tryParse(s['endTime']?.toString() ?? '')?.toLocal();
    final mins = (startDt != null && endDt != null) ? endDt.difference(startDt).inMinutes : 60;

    return AppSurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  startDt != null ? DateFormat('HH:mm').format(startDt) : '--:--',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  startDt != null ? DateFormat('MM/dd').format(startDt) : '',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: cs.onSurfaceVariant,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${mins}min',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: cs.outline,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusBadge(
                      label: AppTheme.classTypeLabel(s['classType']?.toString()),
                      tone: StatusBadge.forClassType(s['classType']?.toString()),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s['title']?.toString() ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                IconMetaRow(
                  icon: Icons.place_outlined,
                  text: '${s['venue']?['name'] ?? ''} · ${s['coach']?['name'] ?? ''}',
                ),
                if (!isUpcoming) ...[
                  const SizedBox(height: 4),
                  IconMetaRow(
                    icon: Icons.waves_rounded,
                    text: '游进 ${myAtt['distanceMeters'] ?? 0}m · ${myAtt['coachComment'] ?? s['commonSummary'] ?? '已完成'}',
                    color: cs.primary,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isUpcoming && attStatus == 'BOOKED')
            OutlinedButton(
              onPressed: () => _openLeaveSheet(myAtt['id'].toString()),
              child: const Text('请假'),
            )
          else
            StatusBadge(
              label: isUpcoming
                  ? AppTheme.attendanceLabel(attStatus)
                  : AppTheme.deductLabel(myAtt['deductStatus']?.toString()),
              tone: BadgeTone.neutral,
            ),
        ],
      ),
    );
  }
}

class _ParentBookTab extends StatefulWidget {
  final Map<String, dynamic> student;
  const _ParentBookTab({super.key, required this.student});

  @override
  State<_ParentBookTab> createState() => _ParentBookTabState();
}

class _ParentBookTabState extends State<_ParentBookTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _oneOnOnePackages = [];
  String? _selectedPkgId;
  List<Map<String, dynamic>> _openSlots = [];
  late final List<DateTime> _next7Days;
  late String _selectedDateStr;

  @override
  void initState() {
    super.initState();
    _next7Days = List.generate(7, (i) => DateTime.now().add(Duration(days: i)));
    _selectedDateStr = DateFormat('yyyy-MM-dd').format(_next7Days[1]);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final pkgRes = await ApiClient.instance.dio.get('/packages', queryParameters: {
        'studentId': widget.student['id'],
        'approvalStatus': 'APPROVED',
      });
      final allPkgs = ((pkgRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final onePkgs = allPkgs.where((p) => p['classType'] == 'ONE_ON_ONE' && p['status'] == 'ACTIVE').toList();
      final selId = onePkgs.any((p) => p['id'] == _selectedPkgId)
          ? _selectedPkgId
          : (onePkgs.isNotEmpty ? onePkgs.first['id'].toString() : null);

      List<Map<String, dynamic>> slots = [];
      if (selId != null) {
        final pkg = onePkgs.firstWhere((p) => p['id'] == selId);
        final coachId = pkg['substituteCoachId'] ?? pkg['primaryCoachId'];
        final slotRes = await ApiClient.instance.dio.get('/scheduling/slots', queryParameters: {
          'status': 'OPEN',
          if (coachId != null) 'coachId': coachId,
        });
        slots = ((slotRes.data as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .where((sl) {
              final dt = DateTime.tryParse(sl['startTime']?.toString() ?? '')?.toLocal();
              return dt != null && dt.isAfter(DateTime.now());
            })
            .toList();
        if (slots.isNotEmpty) {
          final availDates = slots
              .map((sl) => DateFormat('yyyy-MM-dd').format(DateTime.parse(sl['startTime'].toString()).toLocal()))
              .toSet();
          if (!availDates.contains(_selectedDateStr)) {
            _selectedDateStr = availDates.first;
          }
        }
      }

      setState(() {
        _oneOnOnePackages = onePkgs;
        _selectedPkgId = selId;
        _openSlots = slots;
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _confirmBookSheet(Map<String, dynamic> slot) async {
    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '确认预约 1对1 私教',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _kvRow('上课学员', widget.student['name']?.toString() ?? ''),
          const Divider(height: 22),
          _kvRow('预约时段', '${AppTheme.formatDateShort(slot['startTime'])} ${AppTheme.formatClockRange(slot['startTime'], slot['endTime'])}'),
          const Divider(height: 22),
          _kvRow('授课泳馆', slot['venue']?['name']?.toString() ?? ''),
          const Divider(height: 22),
          _kvRow('授课教练', slot['coach']?['name']?.toString() ?? ''),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('确认预约'),
          ),
        ],
      ),
    );
    if (ok == true && _selectedPkgId != null) {
      try {
        await ApiClient.instance.dio.post('/scheduling/book-1v1', data: {
          'slotId': slot['id'],
          'studentId': widget.student['id'],
          'packageId': _selectedPkgId,
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('预约成功，已加入待上日程')));
        }
        await _load();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
      }
    }
  }

  Widget _kvRow(String k, String v) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            v,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: cs.onSurface,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 3, itemHeight: 96);
    if (_oneOnOnePackages.isEmpty) {
      return const Center(
        child: MobileEmptyState(
          icon: Icons.card_membership_rounded,
          title: '当前学员暂无可用 1对1 私教课包',
          subtitle: '精致小班与长训梯队按固定班课表出勤，请直接前往「日程」查看',
        ),
      );
    }

    final cs = Theme.of(context).colorScheme;
    final pkg = _oneOnOnePackages.firstWhere((p) => p['id'] == _selectedPkgId);
    final total = (pkg['totalLessons'] as num?)?.toInt() ?? 0;
    final used = (pkg['consumedLessons'] as num?)?.toInt() ?? 0;
    final pending = (pkg['pendingConfirmLessons'] as num?)?.toInt() ?? 0;
    final remain = total - used - pending;

    final slotDateSet = _openSlots
        .map((sl) => DateFormat('yyyy-MM-dd').format(DateTime.parse(sl['startTime'].toString()).toLocal()))
        .toSet();
    final daySlots = _openSlots.where((sl) {
      final d = DateFormat('yyyy-MM-dd').format(DateTime.parse(sl['startTime'].toString()).toLocal());
      return d == _selectedDateStr;
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          AppSurfaceCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: cs.primaryContainer,
                  child: Icon(Icons.sports_rounded, color: cs.onPrimaryContainer),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pkg['template']?['name']?.toString() ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '绑定主教练：${pkg['primaryCoach']?['name'] ?? '待分配'}',
                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$remain',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: remain <= 3 ? cs.secondary : cs.primary,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                    Text('可约课时', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                  ],
                ),
              ],
            ),
          ),
          const SectionHeading('选择预约日期'),
          HorizontalDateStrip(
            dates: _next7Days,
            selectedDateStr: _selectedDateStr,
            dotDates: slotDateSet,
            onSelect: (ds) => setState(() => _selectedDateStr = ds),
          ),
          SectionHeading(
            '开放预约时段',
            trailing: Text(
              '共 ${daySlots.length} 个空闲',
              style: TextStyle(
                fontSize: 12.5,
                color: cs.onSurfaceVariant,
                fontFeatures: AppTheme.tabularNums,
              ),
            ),
          ),
          if (daySlots.isEmpty)
            const AppSurfaceCard(
              child: MobileEmptyState(
                icon: Icons.event_busy_rounded,
                title: '所选日期暂无空闲号源',
                subtitle: '日历下方带圆点的日期表示有可约时段',
              ),
            )
          else
            LayoutBuilder(
              builder: (ctx, constraints) {
                final cols = constraints.maxWidth >= 640 ? 3 : 2;
                final itemW = (constraints.maxWidth - (cols - 1) * 12) / cols;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: daySlots.map((sl) {
                    return SizedBox(
                      width: itemW,
                      child: AppSurfaceCard(
                        padding: const EdgeInsets.all(14),
                        onTap: remain > 0 ? () => _confirmBookSheet(sl) : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    AppTheme.formatClockRange(sl['startTime'], sl['endTime']),
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: AppTheme.tabularNums,
                                    ),
                                  ),
                                ),
                                const StatusBadge(label: '可约', tone: BadgeTone.primary),
                              ],
                            ),
                            const SizedBox(height: 8),
                            IconMetaRow(
                              icon: Icons.place_outlined,
                              text: sl['venue']?['name']?.toString() ?? '',
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ParentGrowthTab extends StatefulWidget {
  final Map<String, dynamic> student;
  const _ParentGrowthTab({super.key, required this.student});

  @override
  State<_ParentGrowthTab> createState() => _ParentGrowthTabState();
}

class _ParentGrowthTabState extends State<_ParentGrowthTab> {
  bool _loading = true;
  Map<String, dynamic>? _growth;
  String? _selectedTimingKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.dio.get('/training/student/${widget.student['id']}/growth');
      final data = Map<String, dynamic>.from(res.data as Map);
      final timings = (data['timings'] as List?) ?? [];
      String? defKey;
      if (timings.isNotEmpty) {
        final last = timings.last;
        defKey = '${last['stroke']}_${last['distanceMeters']}';
      }
      setState(() {
        _growth = data;
        _selectedTimingKey ??= defKey;
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 4, itemHeight: 112);
    final cs = Theme.of(context).colorScheme;
    final summary = _growth != null ? Map<String, dynamic>.from(_growth!['summary'] as Map) : <String, dynamic>{};
    final skillTree = _growth != null
        ? ((_growth!['skillTree'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : <Map<String, dynamic>>[];
    final timings = _growth != null
        ? ((_growth!['timings'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : <Map<String, dynamic>>[];

    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (final t in timings) {
      grouped.putIfAbsent('${t['stroke']}_${t['distanceMeters']}', () => []).add(t);
    }
    final activeKey = grouped.containsKey(_selectedTimingKey)
        ? _selectedTimingKey
        : (grouped.keys.isNotEmpty ? grouped.keys.first : null);
    final chartPoints = activeKey != null ? grouped[activeKey]! : <Map<String, dynamic>>[];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          AppSurfaceCard(
            color: cs.primaryContainer.withValues(alpha: 0.45),
            borderColor: cs.primary.withValues(alpha: 0.25),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _metricCell(context, '${summary['totalDistanceMeters'] ?? 0}m', '累计总游程'),
                Container(width: 1, height: 34, color: cs.outlineVariant),
                _metricCell(context, '${summary['totalPresentSessions'] ?? 0}节', '出勤打卡'),
                Container(width: 1, height: 34, color: cs.outlineVariant),
                _metricCell(context, '${summary['masteredCount'] ?? 0}/${summary['totalNodes'] ?? 0}', '已掌握技能'),
              ],
            ),
          ),
          const SectionHeading('分段秒表成绩曲线'),
          if (grouped.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: grouped.keys.map((k) {
                  final parts = k.split('_');
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${parts[1]}m ${AppTheme.strokeLabel(parts[0])}'),
                      selected: k == activeKey,
                      onSelected: (_) => setState(() => _selectedTimingKey = k),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
          ],
          AppSurfaceCard(
            child: chartPoints.isEmpty
                ? const MobileEmptyState(
                    icon: Icons.timer_outlined,
                    title: '暂无秒表测验成绩',
                    subtitle: '教练在课堂录入分段测验秒数后将自动绘制提速曲线',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusBadge(
                            label: '最佳纪录 ${chartPoints.map((e) => (e['durationSeconds'] as num).toDouble()).reduce((a, b) => a < b ? a : b)}s',
                            tone: BadgeTone.warning,
                            icon: Icons.emoji_events_outlined,
                          ),
                          const Spacer(),
                          Text(
                            '最近 ${chartPoints.last['durationSeconds']}s',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SwimTimingChart(points: chartPoints),
                    ],
                  ),
          ),
          const SectionHeading('四式泳姿晋级体系'),
          ...skillTree.map((cat) {
            final mastered = (cat['masteredCount'] as num?)?.toInt() ?? 0;
            final total = (cat['totalCount'] as num?)?.toInt() ?? 1;
            final nodes = ((cat['nodes'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

            return AppSurfaceCard(
              margin: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.waves_rounded, color: cs.primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          cat['name']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5),
                        ),
                      ),
                      Text(
                        '$mastered / $total',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: cs.primary,
                          fontSize: 13.5,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: total > 0 ? mastered / total : 0,
                      minHeight: 5,
                      backgroundColor: cs.surfaceContainerHigh,
                      color: cs.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...nodes.map((n) {
                    final st = n['status']?.toString() ?? 'NOT_STARTED';
                    final isMastered = st == 'MASTERED';
                    final isPracticing = st == 'PRACTICING';
                    final iconColor = isMastered
                        ? AppTheme.successColor(context)
                        : isPracticing
                            ? cs.secondary
                            : cs.outline;

                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            isMastered
                                ? Icons.check_circle_rounded
                                : isPracticing
                                    ? Icons.timelapse_rounded
                                    : Icons.radio_button_unchecked_rounded,
                            color: iconColor,
                            size: 19,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              n['name']?.toString() ?? '',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isMastered ? FontWeight.w600 : FontWeight.w400,
                                color: st == 'NOT_STARTED' ? cs.onSurfaceVariant : cs.onSurface,
                              ),
                            ),
                          ),
                          StatusBadge(
                            label: AppTheme.skillStatusLabel(st),
                            tone: isMastered
                                ? BadgeTone.success
                                : isPracticing
                                    ? BadgeTone.warning
                                    : BadgeTone.neutral,
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _metricCell(BuildContext context, String val, String label) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          val,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: cs.onSurface,
            fontFeatures: AppTheme.tabularNums,
          ),
        ),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
      ],
    );
  }
}

class _ParentWalletTab extends StatefulWidget {
  final Map<String, dynamic> student;
  const _ParentWalletTab({super.key, required this.student});

  @override
  State<_ParentWalletTab> createState() => _ParentWalletTabState();
}

class _ParentWalletTabState extends State<_ParentWalletTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _packages = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.dio.get('/packages', queryParameters: {'studentId': widget.student['id']});
      setState(() {
        _packages = ((res.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _openAuditLogsSheet(Map<String, dynamic> pkg) {
    final logs = ((pkg['auditLogs'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    showAppBottomSheet(
      context: context,
      title: '课时变动审计流水',
      child: logs.isEmpty
          ? const MobileEmptyState(icon: Icons.receipt_long_outlined, title: '暂无变动流水')
          : Column(
              children: logs.map((lg) {
                final cs = Theme.of(context).colorScheme;
                final delta = (lg['deltaLessons'] as num?)?.toInt() ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(lg['remark']?.toString() ?? '', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 3),
                            Text(
                              '${AppTheme.formatDateTime(lg['createdAt'])} · 经办人：${lg['operator']?['name'] ?? ''}',
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                                fontFeatures: AppTheme.tabularNums,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (delta != 0)
                        Text(
                          delta > 0 ? '+$delta 节' : '$delta 节',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: delta > 0 ? AppTheme.successColor(context) : cs.secondary,
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 3, itemHeight: 136);
    if (_packages.isEmpty) {
      return const Center(child: MobileEmptyState(icon: Icons.credit_card_off_rounded, title: '名下暂无课时卡包'));
    }

    final cs = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        itemCount: _packages.length,
        itemBuilder: (ctx, i) {
          final p = _packages[i];
          final total = (p['totalLessons'] as num?)?.toInt() ?? 0;
          final consumed = (p['consumedLessons'] as num?)?.toInt() ?? 0;
          final pending = (p['pendingConfirmLessons'] as num?)?.toInt() ?? 0;
          final remain = total - consumed - pending;
          final approval = p['approvalStatus']?.toString() ?? 'APPROVED';

          return AppSurfaceCard(
            margin: const EdgeInsets.only(bottom: 14),
            onTap: () => _openAuditLogsSheet(p),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusBadge(
                      label: AppTheme.classTypeLabel(p['classType']?.toString()),
                      tone: StatusBadge.forClassType(p['classType']?.toString()),
                    ),
                    const Spacer(),
                    StatusBadge(
                      label: approval == 'APPROVED'
                          ? (remain <= 3 ? '余课不足预警' : '有效使用中')
                          : '馆长审批中',
                      tone: approval != 'APPROVED' || remain <= 3 ? BadgeTone.warning : BadgeTone.success,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  p['template']?['name']?.toString() ?? '',
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$remain',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: remain <= 3 ? cs.secondary : cs.primary,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '/ 总 $total 节可用（已消 $consumed · 待确认 $pending）',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: cs.onSurfaceVariant,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total > 0 ? (total - remain) / total : 0,
                    minHeight: 6,
                    backgroundColor: cs.surfaceContainerHigh,
                    color: remain <= 3 ? cs.secondary : cs.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text('主教练：${p['primaryCoach']?['name'] ?? '通用'}', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                    const Spacer(),
                    Text('查看审计流水', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.primary)),
                    Icon(Icons.chevron_right_rounded, size: 18, color: cs.primary),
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
