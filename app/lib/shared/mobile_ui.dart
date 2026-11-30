import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/auth_provider.dart';
import '../core/theme.dart';

enum BadgeTone { primary, warning, info, error, success, neutral }

class AppSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.onTap,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = color ?? (isDark ? cs.surfaceContainer : cs.surfaceContainerLowest);
    final sideColor = borderColor ?? cs.outlineVariant.withValues(alpha: 0.55);

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: sideColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  final String label;
  final BadgeTone tone;
  final IconData? icon;

  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.primary,
    this.icon,
  });

  static BadgeTone forClassType(String? type) {
    switch (type) {
      case 'SMALL_GROUP':
        return BadgeTone.warning;
      case 'LONG_TERM':
        return BadgeTone.info;
      default:
        return BadgeTone.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    late final Color bg;
    late final Color fg;

    switch (tone) {
      case BadgeTone.primary:
        bg = cs.primaryContainer;
        fg = cs.onPrimaryContainer;
        break;
      case BadgeTone.warning:
        bg = cs.secondaryContainer;
        fg = cs.onSecondaryContainer;
        break;
      case BadgeTone.info:
        bg = cs.tertiaryContainer;
        fg = cs.onTertiaryContainer;
        break;
      case BadgeTone.error:
        bg = cs.errorContainer;
        fg = cs.onErrorContainer;
        break;
      case BadgeTone.success:
        bg = isDark ? const Color(0xFF123D24) : const Color(0xFFD8F3E2);
        fg = isDark ? const Color(0xFFA2F2BE) : const Color(0xFF0B3B1E);
        break;
      case BadgeTone.neutral:
        bg = cs.surfaceContainerHigh;
        fg = cs.onSurfaceVariant;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
        ],
      ),
    );
  }
}

class IconMetaRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  final int maxLines;

  const IconMetaRow({
    super.key,
    required this.icon,
    required this.text,
    this.color,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final fg = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icon, size: 15, color: fg),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: fg,
              fontFeatures: AppTheme.tabularNums,
            ),
          ),
        ),
      ],
    );
  }
}

/// Enforces more vertical space above a section heading than below it (craft-floor).
class SectionHeading extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final double topSpacing;

  const SectionHeading(
    this.title, {
    super.key,
    this.trailing,
    this.topSpacing = 22,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(top: topSpacing, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
                letterSpacing: -0.1,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Tonal skeleton state for loading (replaces bare mid-screen spinners).
class AppSkeletonList extends StatefulWidget {
  final int count;
  final double itemHeight;

  const AppSkeletonList({super.key, this.count = 4, this.itemHeight = 96});

  @override
  State<AppSkeletonList> createState() => _AppSkeletonListState();
}

class _AppSkeletonListState extends State<AppSkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    Widget buildBoxes(double alpha) {
      return ListView.separated(
        padding: const EdgeInsets.all(16),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: widget.count,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          height: widget.itemHeight,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh.withValues(alpha: alpha),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 140,
                height: 14,
                decoration: BoxDecoration(
                  color: cs.outlineVariant.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              Container(
                width: 220,
                height: 12,
                decoration: BoxDecoration(
                  color: cs.outlineVariant.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (disableAnim) return buildBoxes(0.7);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => buildBoxes(0.45 + 0.4 * _ctrl.value),
    );
  }
}

Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required String title,
  required Widget child,
  Widget? actionTrailing,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final bottomInset = MediaQuery.viewInsetsOf(ctx).bottom;
      return Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.86,
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      if (actionTrailing != null) actionTrailing,
                      IconButton(
                        tooltip: '关闭',
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(Icons.close_rounded, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.5)),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

void openAccountAndAppearanceSheet(BuildContext context, AuthController auth) {
  showAppBottomSheet(
    context: context,
    title: '账号与外观设置',
    child: StatefulBuilder(
      builder: (ctx, setSt) {
        final cs = Theme.of(ctx).colorScheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: cs.primaryContainer,
                  child: Text(
                    (auth.user?['name']?.toString() ?? 'U').substring(0, 1),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        auth.user?['name']?.toString() ?? '',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        auth.user?['phone']?.toString() ?? '',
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
            if (auth.roles.length > 1) ...[
              const SectionHeading('切换工作台身份', topSpacing: 20),
              ...auth.roles.map((r) {
                final active = r == auth.activeRole;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: active ? cs.primary : cs.outlineVariant.withValues(alpha: 0.6),
                        width: active ? 1.5 : 1,
                      ),
                    ),
                    tileColor: active ? cs.primaryContainer.withValues(alpha: 0.35) : null,
                    leading: Icon(
                      r == 'MANAGER'
                          ? Icons.insights_rounded
                          : r == 'COACH'
                              ? Icons.sports_rounded
                              : Icons.family_restroom_rounded,
                      color: active ? cs.primary : cs.onSurfaceVariant,
                    ),
                    title: Text(
                      r == 'MANAGER'
                          ? '馆长管理端'
                          : r == 'COACH'
                              ? '教练工作台'
                              : '家长学员端',
                      style: TextStyle(fontWeight: active ? FontWeight.w700 : FontWeight.w500),
                    ),
                    trailing: active ? Icon(Icons.check_circle_rounded, color: cs.primary) : null,
                    onTap: () {
                      Navigator.pop(ctx);
                      auth.switchRole(r);
                    },
                  ),
                );
              }),
            ],
            const SectionHeading('外观模式', topSpacing: 16),
            SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('跟随系统'), icon: Icon(Icons.brightness_auto_rounded, size: 18)),
                ButtonSegment(value: ThemeMode.light, label: Text('浅色'), icon: Icon(Icons.light_mode_outlined, size: 18)),
                ButtonSegment(value: ThemeMode.dark, label: Text('深色'), icon: Icon(Icons.dark_mode_outlined, size: 18)),
              ],
              selected: {auth.themeMode},
              onSelectionChanged: (s) {
                auth.setThemeMode(s.first);
                setSt(() {});
              },
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: cs.error,
                side: BorderSide(color: cs.error.withValues(alpha: 0.45)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                auth.logout();
              },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('退出当前账号'),
            ),
          ],
        );
      },
    ),
  );
}

/// Material 3 compliant segmented switcher (>= 48dp touch target, dynamic font-scale safe).
class PillSegmentedBar extends StatelessWidget {
  final List<String> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const PillSegmentedBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: List.generate(items.length, (i) {
            final active = i == selectedIndex;
            return Expanded(
              child: Semantics(
                selected: active,
                button: true,
                child: Material(
                  color: active ? cs.surfaceContainerLowest : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => onChanged(i),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 40),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                          child: Text(
                            items[i],
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? cs.onSurface : cs.onSurfaceVariant,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Dynamic-type safe horizontal date strip with Material ripple & >= 48dp tap width.
class HorizontalDateStrip extends StatelessWidget {
  final List<DateTime> dates;
  final String selectedDateStr;
  final ValueChanged<String> onSelect;
  final Set<String>? dotDates;

  const HorizontalDateStrip({
    super.key,
    required this.dates,
    required this.selectedDateStr,
    required this.onSelect,
    this.dotDates,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: dates.map((d) {
          final ds = DateFormat('yyyy-MM-dd').format(d);
          final selected = ds == selectedDateStr;
          final isToday = ds == todayStr;
          final hasDot = dotDates?.contains(ds) ?? false;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              selected: selected,
              button: true,
              label: '${d.month}月${d.day}日 ${hasDot ? "有可约时段" : ""}',
              child: Material(
                color: selected ? cs.primary : cs.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onSelect(ds),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 60, minHeight: 72),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isToday ? '今天' : weekdays[d.weekday - 1],
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: selected ? cs.onPrimary.withValues(alpha: 0.88) : cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: selected ? cs.onPrimary : cs.onSurface,
                              fontFeatures: AppTheme.tabularNums,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasDot
                                  ? (selected ? cs.onPrimary : cs.primary)
                                  : Colors.transparent,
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
        }).toList(),
      ),
    );
  }
}

class MobileEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const MobileEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: cs.primary),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cs.onSurface),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, height: 1.45),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}
