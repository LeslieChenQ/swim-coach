import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../shared/mobile_ui.dart';

class NotificationsSheet extends StatefulWidget {
  const NotificationsSheet({super.key});

  @override
  State<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<NotificationsSheet> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.dio.get('/notifications');
      final raw = (res.data['items'] as List?) ?? [];
      setState(() {
        _items = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _markAllRead() async {
    await ApiClient.instance.dio.post('/notifications/read-all');
    await _load();
  }

  IconData _typeIcon(String? type) {
    switch (type) {
      case 'LOW_BALANCE':
        return Icons.campaign_outlined;
      case 'CONFIRM_DEDUCT':
        return Icons.fact_check_outlined;
      case 'BOOKING':
        return Icons.event_available_outlined;
      case 'LEAVE':
        return Icons.event_busy_outlined;
      case 'PACKAGE_APPROVAL':
        return Icons.verified_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.78,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
            child: Row(
              children: [
                Text(
                  '消息与续费提醒',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: cs.onSurface),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _markAllRead,
                  child: const Text('全部已读'),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
          Expanded(
            child: _loading
                ? const AppSkeletonList(count: 4, itemHeight: 82)
                : _items.isEmpty
                    ? const Center(
                        child: MobileEmptyState(
                          icon: Icons.notifications_none_rounded,
                          title: '暂无未读或历史通知',
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) {
                          final item = _items[i];
                          final isRead = item['isRead'] == true;
                          final isAlert = item['type'] == 'LOW_BALANCE' || item['type'] == 'CONFIRM_DEDUCT';
                          final accent = isAlert ? cs.secondary : cs.primary;

                          return AppSurfaceCard(
                            borderColor: isRead ? null : accent.withValues(alpha: 0.55),
                            onTap: () async {
                              if (!isRead) {
                                await ApiClient.instance.dio.patch('/notifications/${item['id']}/read');
                                _load();
                              }
                            },
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: isAlert ? cs.secondaryContainer : cs.primaryContainer,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    _typeIcon(item['type']?.toString()),
                                    color: isAlert ? cs.onSecondaryContainer : cs.onPrimaryContainer,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          if (!isRead)
                                            Container(
                                              width: 7,
                                              height: 7,
                                              margin: const EdgeInsets.only(right: 6),
                                              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                                            ),
                                          Expanded(
                                            child: Text(
                                              item['title']?.toString() ?? '',
                                              style: TextStyle(
                                                fontWeight: isRead ? FontWeight.w600 : FontWeight.w700,
                                                fontSize: 14,
                                                color: cs.onSurface,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        item['content']?.toString() ?? '',
                                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, height: 1.42),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        AppTheme.formatDateTime(item['createdAt']),
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: cs.outline,
                                          fontFeatures: AppTheme.tabularNums,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
