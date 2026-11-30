import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../shared/mobile_ui.dart';
import '../../shared/responsive_scaffold.dart';

class CoachWorkspace extends StatefulWidget {
  const CoachWorkspace({super.key});

  @override
  State<CoachWorkspace> createState() => _CoachWorkspaceState();
}

class _CoachWorkspaceState extends State<CoachWorkspace> {
  final GlobalKey<_CoachStudentsTabState> _studentsKey = GlobalKey<_CoachStudentsTabState>();

  @override
  Widget build(BuildContext context) {
    return ResponsiveRoleScaffold(
      workspaceTitle: '教练工作台',
      tabs: [
        const NavTabItem(
          label: '带课',
          appBarTitle: '池边带课台',
          icon: Icons.assignment_turned_in_outlined,
          selectedIcon: Icons.assignment_turned_in_rounded,
          page: _CoachSessionsTab(),
        ),
        const NavTabItem(
          label: '放号',
          appBarTitle: '1对1 放号与代约',
          icon: Icons.grid_view_outlined,
          selectedIcon: Icons.grid_view_rounded,
          page: _CoachSlotsTab(),
        ),
        NavTabItem(
          label: '学员',
          appBarTitle: '学员名册与录课',
          icon: Icons.people_alt_outlined,
          selectedIcon: Icons.people_alt_rounded,
          page: _CoachStudentsTab(key: _studentsKey),
          fab: FloatingActionButton.extended(
            onPressed: () => _studentsKey.currentState?.openNewStudentSheet(),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('新建学员'),
          ),
        ),
        const NavTabItem(
          label: '收入',
          appBarTitle: '月度课时费明细',
          icon: Icons.account_balance_wallet_outlined,
          selectedIcon: Icons.account_balance_wallet_rounded,
          page: _CoachIncomeTab(),
        ),
      ],
    );
  }
}

class _CoachSessionsTab extends StatefulWidget {
  const _CoachSessionsTab();

  @override
  State<_CoachSessionsTab> createState() => _CoachSessionsTabState();
}

class _CoachSessionsTabState extends State<_CoachSessionsTab> {
  bool _loading = true;
  int _tabIdx = 0;
  List<Map<String, dynamic>> _pendingLeaves = [];
  List<Map<String, dynamic>> _sessions = [];
  List<Map<String, dynamic>> _skillCategories = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final [leaveRes, sesRes, treeRes] = await Future.wait([
        ApiClient.instance.dio.get('/attendance', queryParameters: {'leavePendingOnly': 'true'}),
        ApiClient.instance.dio.get('/scheduling/sessions', queryParameters: {'roleView': 'COACH'}),
        ApiClient.instance.dio.get('/training/skill-tree'),
      ]);
      setState(() {
        _pendingLeaves = ((leaveRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _sessions = ((sesRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _skillCategories = ((treeRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _reviewLeave(String attId, bool approve) async {
    try {
      await ApiClient.instance.dio.post('/attendance/$attId/review-leave', data: {
        'approve': approve,
        'note': approve ? '教练已准假免扣课时' : '临近开课泳道已预留，未批准免扣请假',
      });
      await _load();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
    }
  }

  Future<void> _openRollcallModal(Map<String, dynamic> session) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _PoolsideRollcallSheet(session: session, skillCategories: _skillCategories),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 4, itemHeight: 118);
    final cs = Theme.of(context).colorScheme;
    final pendingList = _sessions.where((s) => s['status'] == 'SCHEDULED').toList();
    final doneList = _sessions.where((s) => s['status'] == 'COMPLETED').toList().reversed.toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          ..._pendingLeaves.map(
            (lv) => AppSurfaceCard(
              margin: const EdgeInsets.only(bottom: 14),
              borderColor: cs.secondary.withValues(alpha: 0.6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const StatusBadge(label: '临时请假待批', tone: BadgeTone.warning, icon: Icons.schedule_rounded),
                      const Spacer(),
                      Text(
                        AppTheme.formatTimeRange(lv['session']?['startTime'], lv['session']?['endTime']),
                        style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontFeatures: AppTheme.tabularNums),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('${lv['student']?['name']} · ${lv['session']?['title']}', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('请假事由：${lv['leaveReason'] ?? '家长临时申请'}', style: TextStyle(fontSize: 13.5, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _reviewLeave(lv['id'].toString(), false),
                          child: const Text('驳回'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () => _reviewLeave(lv['id'].toString(), true),
                          child: const Text('准假免扣课时'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          PillSegmentedBar(
            items: ['待点名课次 (${pendingList.length})', '已完结 (${doneList.length})'],
            selectedIndex: _tabIdx,
            onChanged: (i) => setState(() => _tabIdx = i),
          ),
          const SizedBox(height: 14),
          if (_tabIdx == 0)
            if (pendingList.isEmpty)
              const MobileEmptyState(
                icon: Icons.pool_rounded,
                title: '当前暂无待点名课次',
                subtitle: '前往底部「放号」可批量开放未来 1对1 可约时段',
              )
            else
              ...pendingList.map((s) {
                final atts = (s['attendances'] as List?) ?? [];
                final names = atts.map((a) => a['student']?['name'] ?? '').where((n) => n.toString().isNotEmpty).join('、');
                return AppSurfaceCard(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StatusBadge(
                            label: AppTheme.classTypeLabel(s['classType']?.toString()),
                            tone: StatusBadge.forClassType(s['classType']?.toString()),
                          ),
                          const Spacer(),
                          Text(
                            AppTheme.formatTimeRange(s['startTime'], s['endTime']),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: cs.primary,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(s['title']?.toString() ?? '', style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      IconMetaRow(icon: Icons.place_outlined, text: s['venue']?['name']?.toString() ?? ''),
                      const SizedBox(height: 4),
                      IconMetaRow(icon: Icons.group_outlined, text: '参训学员 (${atts.length}人)：$names'),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _openRollcallModal(s),
                          icon: const Icon(Icons.edit_note_rounded, size: 20),
                          label: const Text('池边点名与记录成绩'),
                        ),
                      ),
                    ],
                  ),
                );
              })
          else if (doneList.isEmpty)
            const MobileEmptyState(icon: Icons.history_rounded, title: '暂无已完结记录')
          else
            ...doneList.take(20).map((s) {
              final atts = (s['attendances'] as List?) ?? [];
              return AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: AppTheme.successColor(context), size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s['title']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                          const SizedBox(height: 4),
                          Text(
                            '${AppTheme.formatTimeRange(s['startTime'], s['endTime'])} · 游程 ${s['batchDistanceMeters'] ?? 0}m · ${atts.length}人',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _PoolsideRollcallSheet extends StatefulWidget {
  final Map<String, dynamic> session;
  final List<Map<String, dynamic>> skillCategories;

  const _PoolsideRollcallSheet({required this.session, required this.skillCategories});

  @override
  State<_PoolsideRollcallSheet> createState() => _PoolsideRollcallSheetState();
}

class _PoolsideRollcallSheetState extends State<_PoolsideRollcallSheet> {
  int _batchDistance = 800;
  final _summaryCtrl = TextEditingController();
  bool _submitting = false;
  late List<Map<String, dynamic>> _drafts;

  @override
  void initState() {
    super.initState();
    final atts = ((widget.session['attendances'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    _drafts = atts.map((a) {
      final orig = a['attendanceStatus']?.toString() ?? 'BOOKED';
      return {
        'attendanceId': a['id'],
        'studentName': a['student']?['name'] ?? '学员',
        'attendanceStatus': orig == 'LEAVE_APPROVED' ? 'LEAVE_APPROVED' : 'PRESENT',
        'commentCtrl': TextEditingController(),
        'timings': <Map<String, dynamic>>[],
        'skillUpdates': <Map<String, String>>[],
      };
    }).toList();
  }

  Future<void> _openTimingSheet(Map<String, dynamic> rec) async {
    String stroke = 'FREESTYLE';
    int dist = 50;
    final secCtrl = TextEditingController();

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '记秒表成绩 · ${rec['studentName']}',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['FREESTYLE', 'BREASTSTROKE', 'BACKSTROKE', 'BUTTERFLY', 'MEDLEY']
                  .map(
                    (s) => ChoiceChip(
                      label: Text(AppTheme.strokeLabel(s)),
                      selected: stroke == s,
                      onSelected: (_) => setSt(() => stroke = s),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [25, 50, 100, 200]
                  .map((d) => ButtonSegment(value: d, label: Text('${d}m')))
                  .toList(),
              selected: {dist},
              onSelectionChanged: (s) => setSt(() => dist = s.first),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: secCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, fontFeatures: AppTheme.tabularNums),
              decoration: const InputDecoration(
                labelText: '用时秒数（如 42.50）',
                prefixIcon: Icon(Icons.timer_outlined),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('确认添加')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final sec = double.tryParse(secCtrl.text.trim()) ?? 0;
      if (sec > 0) {
        setState(() {
          (rec['timings'] as List).add({'stroke': stroke, 'distanceMeters': dist, 'durationSeconds': sec});
        });
      }
    }
  }

  Future<void> _openSkillSheet(Map<String, dynamic> rec) async {
    int catIdx = 0;
    String status = 'MASTERED';
    if (widget.skillCategories.isEmpty) return;

    await showAppBottomSheet(
      context: context,
      title: '更新泳姿技能 · ${rec['studentName']}',
      child: StatefulBuilder(
        builder: (ctx, setSt) {
          final cs = Theme.of(ctx).colorScheme;
          final cat = widget.skillCategories[catIdx];
          final nodes = ((cat['nodes'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PillSegmentedBar(
                items: const ['标记为已掌握', '标记为练习中'],
                selectedIndex: status == 'MASTERED' ? 0 : 1,
                onChanged: (i) => setSt(() => status = i == 0 ? 'MASTERED' : 'PRACTICING'),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(widget.skillCategories.length, (i) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(widget.skillCategories[i]['name'].toString()),
                        selected: i == catIdx,
                        onSelected: (_) => setSt(() => catIdx = i),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 12),
              ...nodes.map((n) {
                final nid = n['id'].toString();
                final picked = (rec['skillUpdates'] as List<Map<String, String>>).any((e) => e['skillNodeId'] == nid);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: Text(n['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  trailing: Icon(
                    picked ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                    color: picked ? AppTheme.successColor(ctx) : cs.primary,
                  ),
                  onTap: () {
                    setState(() {
                      (rec['skillUpdates'] as List<Map<String, String>>).removeWhere((e) => e['skillNodeId'] == nid);
                      (rec['skillUpdates'] as List<Map<String, String>>).add({
                        'skillNodeId': nid,
                        'nodeName': n['name'].toString(),
                        'status': status,
                      });
                    });
                    setSt(() {});
                  },
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      await ApiClient.instance.dio.post(
        '/attendance/session/${widget.session['id']}/rollcall',
        data: {
          'batchDistanceMeters': _batchDistance,
          'commonSummary': _summaryCtrl.text.trim(),
          'records': _drafts.map((r) {
            return {
              'attendanceId': r['attendanceId'],
              'attendanceStatus': r['attendanceStatus'],
              'coachComment': (r['commentCtrl'] as TextEditingController).text.trim(),
              'timings': r['timings'],
              'skillUpdates': (r['skillUpdates'] as List<Map<String, String>>)
                  .map((s) => {'skillNodeId': s['skillNodeId'], 'status': s['status']})
                  .toList(),
            };
          }).toList(),
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('点名与成长档案已提交，已通知家长确认消课')));
        Navigator.pop(context, true);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.88,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '课堂点名 · ${widget.session['title']}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('全班统填训练游程', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(
                        '$_batchDistance m',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                          fontFeatures: AppTheme.tabularNums,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [300, 500, 800, 1000, 1500, 2000]
                        .map(
                          (m) => ChoiceChip(
                            label: Text('${m}m', style: const TextStyle(fontFeatures: AppTheme.tabularNums)),
                            selected: _batchDistance == m,
                            onSelected: (_) => setState(() => _batchDistance = m),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _summaryCtrl,
                    decoration: const InputDecoration(hintText: '课堂公共小结 / 陆上动作练习作业（选填）'),
                  ),
                  const SectionHeading('参训学员明细'),
                  ..._drafts.map((rec) {
                    final st = rec['attendanceStatus'] as String;
                    final timings = rec['timings'] as List<Map<String, dynamic>>;
                    final skills = rec['skillUpdates'] as List<Map<String, String>>;

                    return AppSurfaceCard(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rec['studentName'].toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 10),
                          SegmentedButton<String>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(value: 'PRESENT', label: Text('出勤消课')),
                              ButtonSegment(value: 'LEAVE_APPROVED', label: Text('准假免扣')),
                              ButtonSegment(value: 'ABSENT_DEDUCT', label: Text('旷课扣课')),
                            ],
                            selected: {st},
                            onSelectionChanged: (s) => setState(() => rec['attendanceStatus'] = s.first),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _openTimingSheet(rec),
                                  icon: const Icon(Icons.timer_outlined, size: 18),
                                  label: const Text('记秒表'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _openSkillSheet(rec),
                                  icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                                  label: const Text('点亮技能'),
                                ),
                              ),
                            ],
                          ),
                          if (timings.isNotEmpty || skills.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                ...timings.map(
                                  (t) => InputChip(
                                    avatar: const Icon(Icons.timer_outlined, size: 15),
                                    label: Text('${t['distanceMeters']}m${AppTheme.strokeLabel(t['stroke']?.toString())} ${t['durationSeconds']}s'),
                                    onDeleted: () => setState(() => timings.remove(t)),
                                  ),
                                ),
                                ...skills.map(
                                  (s) => InputChip(
                                    avatar: const Icon(Icons.verified_outlined, size: 15),
                                    label: Text('${s['nodeName']}'),
                                    onDeleted: () => setState(() => skills.remove(s)),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          TextField(
                            controller: rec['commentCtrl'] as TextEditingController,
                            decoration: const InputDecoration(hintText: '个人专属动作点评（选填）'),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: Text(_submitting ? '正在提交...' : '提交点名并发送消课确认'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoachSlotsTab extends StatefulWidget {
  const _CoachSlotsTab();

  @override
  State<_CoachSlotsTab> createState() => _CoachSlotsTabState();
}

class _CoachSlotsTabState extends State<_CoachSlotsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _venues = [];
  List<Map<String, dynamic>> _mySlots = [];
  List<Map<String, dynamic>> _active1v1Packages = [];
  String? _venueId;
  late List<DateTime> _days;
  late String _activeDateStr;
  final Set<int> _pickedHours = {10, 14, 16, 17};

  @override
  void initState() {
    super.initState();
    _days = List.generate(7, (i) => DateTime.now().add(Duration(days: i + 1)));
    _activeDateStr = DateFormat('yyyy-MM-dd').format(_days.first);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final meRes = await ApiClient.instance.dio.get('/auth/me');
      final myId = meRes.data['user']['id'].toString();
      final [vRes, slRes, pkgRes] = await Future.wait([
        ApiClient.instance.dio.get('/venues'),
        ApiClient.instance.dio.get('/scheduling/slots', queryParameters: {'coachId': myId}),
        ApiClient.instance.dio.get('/packages', queryParameters: {'approvalStatus': 'APPROVED'}),
      ]);
      final venues = ((vRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      setState(() {
        _venues = venues;
        _venueId ??= venues.isNotEmpty ? venues.first['id'].toString() : null;
        _mySlots = ((slRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _active1v1Packages = ((pkgRes.data as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .where((p) => p['classType'] == 'ONE_ON_ONE' && p['status'] == 'ACTIVE')
            .toList();
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _publishDaySlots() async {
    if (_venueId == null || _pickedHours.isEmpty) return;
    try {
      final res = await ApiClient.instance.dio.post('/scheduling/slots/batch', data: {
        'venueId': _venueId,
        'dates': [_activeDateStr],
        'hours': _pickedHours.toList(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已开放 $_activeDateStr 共 ${res.data['createdCount']} 个可约时段')),
        );
      }
      await _load();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
    }
  }

  Future<void> _openProxyBookSheet(Map<String, dynamic> slot) async {
    if (_active1v1Packages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('暂无持有有效 1对1 课包的学员')));
      return;
    }
    await showAppBottomSheet(
      context: context,
      title: '代学员排课 (${AppTheme.formatClockRange(slot['startTime'], slot['endTime'])})',
      child: Column(
        children: _active1v1Packages.map((p) {
          final remain = (p['totalLessons'] as int) - (p['consumedLessons'] as int) - (p['pendingConfirmLessons'] as int);
          return ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(p['student']?['name']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${p['template']?['name']} · 剩余 $remain 节'),
            trailing: FilledButton.tonal(
              onPressed: () async {
                try {
                  await ApiClient.instance.dio.post('/scheduling/book-1v1', data: {
                    'slotId': slot['id'],
                    'studentId': p['studentId'],
                    'packageId': p['id'],
                  });
                  if (mounted) Navigator.pop(context);
                  await _load();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
                }
              },
              child: const Text('排入'),
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 3, itemHeight: 110);
    final cs = Theme.of(context).colorScheme;
    final openSlotsOnDay = _mySlots.where((sl) {
      final ds = DateFormat('yyyy-MM-dd').format(DateTime.parse(sl['startTime'].toString()).toLocal());
      return ds == _activeDateStr;
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _venues.map((v) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: const Icon(Icons.place_outlined, size: 17),
                    label: Text(v['name'].toString()),
                    selected: v['id'] == _venueId,
                    onSelected: (_) => setState(() => _venueId = v['id'].toString()),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          HorizontalDateStrip(
            dates: _days,
            selectedDateStr: _activeDateStr,
            onSelect: (ds) => setState(() => _activeDateStr = ds),
          ),
          const SectionHeading('勾选开放整点（每节 60 分钟）'),
          AppSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [9, 10, 11, 14, 15, 16, 17, 19, 20].map((h) {
                    final sel = _pickedHours.contains(h);
                    return FilterChip(
                      label: Text(
                        '${h.toString().padLeft(2, '0')}:00',
                        style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: AppTheme.tabularNums),
                      ),
                      selected: sel,
                      onSelected: (v) => setState(() => v ? _pickedHours.add(h) : _pickedHours.remove(h)),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _publishDaySlots,
                  icon: const Icon(Icons.publish_rounded, size: 18),
                  label: Text('开放 $_activeDateStr 选中时段'),
                ),
              ],
            ),
          ),
          SectionHeading('当日已发布时段 (${openSlotsOnDay.length})'),
          if (openSlotsOnDay.isEmpty)
            const MobileEmptyState(icon: Icons.schedule_rounded, title: '该日暂未发布可约时段')
          else
            ...openSlotsOnDay.map((sl) {
              final isOpen = sl['status'] == 'OPEN';
              return AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Text(
                      AppTheme.formatClockRange(sl['startTime'], sl['endTime']),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTheme.tabularNums,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(sl['venue']?['name']?.toString() ?? '', style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                    ),
                    if (isOpen) ...[
                      FilledButton.tonal(
                        onPressed: () => _openProxyBookSheet(sl),
                        child: const Text('代约'),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: '关闭空闲时段',
                        onPressed: () async {
                          await ApiClient.instance.dio.delete('/scheduling/slots/${sl['id']}');
                          _load();
                        },
                        icon: Icon(Icons.delete_outline_rounded, color: cs.onSurfaceVariant),
                      ),
                    ] else
                      const StatusBadge(label: '已预约', tone: BadgeTone.success),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _CoachStudentsTab extends StatefulWidget {
  const _CoachStudentsTab({super.key});

  @override
  State<_CoachStudentsTab> createState() => _CoachStudentsTabState();
}

class _CoachStudentsTabState extends State<_CoachStudentsTab> {
  bool _loading = true;
  final _searchCtrl = TextEditingController();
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
      final [stRes, tplRes, vRes] = await Future.wait([
        ApiClient.instance.dio.get('/users/students', queryParameters: {
          if (_searchCtrl.text.trim().isNotEmpty) 'keyword': _searchCtrl.text.trim(),
        }),
        ApiClient.instance.dio.get('/packages/templates'),
        ApiClient.instance.dio.get('/venues'),
      ]);
      setState(() {
        _students = ((stRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _templates = ((tplRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _venues = ((vRes.data as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> openNewStudentSheet() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final parentCtrl = TextEditingController();
    String level = '零基础';

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '新建学员档案',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: '学员姓名 *')),
            const SizedBox(height: 12),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              style: const TextStyle(fontFeatures: AppTheme.tabularNums),
              decoration: const InputDecoration(labelText: '家长手机号 (同号登录自动认领) *'),
            ),
            const SizedBox(height: 12),
            TextField(controller: parentCtrl, decoration: const InputDecoration(labelText: '家长称呼（如 王妈妈）')),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ['零基础', '熟悉水性', '蛙泳进阶', '蛙自掌握', '四式长训队']
                  .map(
                    (lv) => ChoiceChip(
                      label: Text(lv),
                      selected: level == lv,
                      onSelected: (_) => setSt(() => level = lv),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () async {
                try {
                  await ApiClient.instance.dio.post('/users/students', data: {
                    'name': nameCtrl.text.trim(),
                    'guardianPhone': phoneCtrl.text.trim(),
                    'guardianName': parentCtrl.text.trim(),
                    'levelTag': level,
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
                }
              },
              child: const Text('创建学员档案'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  Future<void> _openEnrollApplySheet(Map<String, dynamic> student) async {
    if (_templates.isEmpty) return;
    Map<String, dynamic> selTpl = _templates.first;
    String? selVenueId = _venues.isNotEmpty ? _venues.first['id'].toString() : null;
    final lessonsCtrl = TextEditingController(text: '${selTpl['totalLessons']}');
    final priceCtrl = TextEditingController(text: '${selTpl['referencePrice']}');
    final noteCtrl = TextEditingController();

    final ok = await showAppBottomSheet<bool>(
      context: context,
      title: '申请录课包 · ${student['name']}',
      child: StatefulBuilder(
        builder: (ctx, setSt) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: selTpl['id'].toString(),
              decoration: const InputDecoration(labelText: '选择课包模板'),
              items: _templates
                  .map((t) => DropdownMenuItem(value: t['id'].toString(), child: Text('${t['name']} (¥${t['referencePrice']})')))
                  .toList(),
              onChanged: (v) {
                final f = _templates.firstWhere((e) => e['id'] == v);
                setSt(() {
                  selTpl = f;
                  lessonsCtrl.text = '${f['totalLessons']}';
                  priceCtrl.text = '${f['referencePrice']}';
                });
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: lessonsCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontFeatures: AppTheme.tabularNums),
                    decoration: const InputDecoration(labelText: '总课时数'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontFeatures: AppTheme.tabularNums),
                    decoration: const InputDecoration(labelText: '线下实收(¥)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(controller: noteCtrl, decoration: const InputDecoration(labelText: '收款备注（如前台扫码收款）')),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () async {
                try {
                  final res = await ApiClient.instance.dio.post('/packages/enroll', data: {
                    'studentId': student['id'],
                    'templateId': selTpl['id'],
                    'venueId': selVenueId,
                    'totalLessons': int.tryParse(lessonsCtrl.text.trim()),
                    'paidAmount': double.tryParse(priceCtrl.text.trim()) ?? 0,
                    'paymentNote': noteCtrl.text.trim(),
                  });
                  final direct = res.data['approvalStatus'] == 'APPROVED';
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(direct ? '课包已直接开通生效' : '已提交录课单，等待馆长审批')),
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ApiClient.extractError(e))));
                }
              },
              child: const Text('提交录课申请'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _searchCtrl,
            onSubmitted: (_) => _load(),
            decoration: InputDecoration(
              hintText: '搜索学员姓名或家长手机号',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: IconButton(
                tooltip: '搜索',
                onPressed: _load,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const AppSkeletonList(count: 4, itemHeight: 100)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    itemCount: _students.length,
                    itemBuilder: (ctx, i) {
                      final st = _students[i];
                      final pkgs = ((st['packages'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                      return AppSurfaceCard(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundColor: cs.primaryContainer,
                                  child: Icon(
                                    st['gender'] == 'F' ? Icons.face_3_rounded : Icons.face_6_rounded,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(st['name']?.toString() ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                          const SizedBox(width: 8),
                                          StatusBadge(label: st['levelTag']?.toString() ?? '', tone: BadgeTone.neutral),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${st['guardianName'] ?? '家长'} · ${st['guardianPhone']}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: cs.onSurfaceVariant,
                                          fontFeatures: AppTheme.tabularNums,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: () => _openEnrollApplySheet(st),
                                  child: const Text('录课包'),
                                ),
                              ],
                            ),
                            if (pkgs.isNotEmpty) ...[
                              const Divider(height: 22),
                              ...pkgs.map((p) {
                                final remain = (p['totalLessons'] as int) - (p['consumedLessons'] as int) - (p['pendingConfirmLessons'] as int);
                                final low = remain <= 3;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          p['template']?['name']?.toString() ?? '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      ),
                                      Text(
                                        '余 $remain / ${p['totalLessons']} 节',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: low ? cs.secondary : cs.primary,
                                          fontFeatures: AppTheme.tabularNums,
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
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _CoachIncomeTab extends StatefulWidget {
  const _CoachIncomeTab();

  @override
  State<_CoachIncomeTab> createState() => _CoachIncomeTabState();
}

class _CoachIncomeTabState extends State<_CoachIncomeTab> {
  bool _loading = true;
  String _month = DateFormat('yyyy-MM').format(DateTime.now());
  Map<String, dynamic>? _myData;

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
      final res = await ApiClient.instance.dio.get('/reports/coach-payroll', queryParameters: {
        'month': _month,
        'roleView': 'COACH',
      });
      final list = (res.data['coaches'] as List?) ?? [];
      setState(() {
        _myData = list.isNotEmpty ? Map<String, dynamic>.from(list.first as Map) : null;
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppSkeletonList(count: 4, itemHeight: 92);
    final cs = Theme.of(context).colorScheme;
    final records = _myData != null
        ? ((_myData!['records'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : <Map<String, dynamic>>[];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          AppSurfaceCard(
            color: cs.primaryContainer.withValues(alpha: 0.45),
            borderColor: cs.primary.withValues(alpha: 0.25),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: '上个月',
                      onPressed: () => _shiftMonth(-1),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Text(
                      '$_month 结算周期',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, fontFeatures: AppTheme.tabularNums),
                    ),
                    IconButton(
                      tooltip: '下个月',
                      onPressed: () => _shiftMonth(1),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '¥ ${_myData?['confirmedFeeTotal'] ?? 0}',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '待家长确认预估：+¥${_myData?['pendingFeeTotal'] ?? 0} (${_myData?['pendingConfirmCount'] ?? 0}节)',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: cs.onSurfaceVariant,
                    fontFeatures: AppTheme.tabularNums,
                  ),
                ),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _countCol(context, '${_myData?['oneOnOneConfirmed'] ?? 0}节', '1对1私教'),
                    _countCol(context, '${_myData?['smallGroupConfirmed'] ?? 0}节', '精致小班'),
                    _countCol(context, '${_myData?['longTermConfirmed'] ?? 0}节', '长训梯队'),
                  ],
                ),
              ],
            ),
          ),
          const SectionHeading('消课入账流水'),
          if (records.isEmpty)
            const MobileEmptyState(icon: Icons.receipt_long_rounded, title: '当月暂无消课计提明细')
          else
            ...records.map((r) {
              final ok = r['deductStatus'] == 'CONFIRMED';
              return AppSurfaceCard(
                margin: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${r['studentName']} · ${r['sessionTitle']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                          const SizedBox(height: 4),
                          Text(
                            '${AppTheme.formatDateTime(r['startTime'])} · ${r['venueName']}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '+¥${r['feeEarned']}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: ok ? AppTheme.successColor(context) : cs.secondary,
                            fontFeatures: AppTheme.tabularNums,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(ok ? '已入账' : '待确认', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _countCol(BuildContext context, String val, String label) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          val,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15.5,
            color: cs.onSurface,
            fontFeatures: AppTheme.tabularNums,
          ),
        ),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
      ],
    );
  }
}
