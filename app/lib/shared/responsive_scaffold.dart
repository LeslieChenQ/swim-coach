import 'package:flutter/material.dart';
import '../core/auth_provider.dart';
import '../features/notifications/notifications_sheet.dart';
import 'mobile_ui.dart';

class NavTabItem {
  final String label;
  final String? appBarTitle;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
  final int badgeCount;
  final Widget? fab;

  const NavTabItem({
    required this.label,
    this.appBarTitle,
    required this.icon,
    required this.selectedIcon,
    required this.page,
    this.badgeCount = 0,
    this.fab,
  });
}

class ResponsiveRoleScaffold extends StatefulWidget {
  final String workspaceTitle;
  final List<NavTabItem> tabs;
  final Widget? headerBottom;
  final List<Widget>? extraActions;

  const ResponsiveRoleScaffold({
    super.key,
    required this.workspaceTitle,
    required this.tabs,
    this.headerBottom,
    this.extraActions,
  });

  @override
  State<ResponsiveRoleScaffold> createState() => _ResponsiveRoleScaffoldState();
}

class _ResponsiveRoleScaffoldState extends State<ResponsiveRoleScaffold> {
  int _index = 0;

  String _roleLabel(String r) {
    switch (r) {
      case 'MANAGER':
        return '馆长端';
      case 'COACH':
        return '教练端';
      default:
        return '家长端';
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthController.instance;
    return ListenableBuilder(
      listenable: auth,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final width = MediaQuery.sizeOf(context).width;
        final safeIndex = _index < widget.tabs.length ? _index : 0;
        final activeTab = widget.tabs[safeIndex];
        final screenTitle = activeTab.appBarTitle ?? activeTab.label;

        final actions = <Widget>[
          if (widget.extraActions != null) ...widget.extraActions!,
          IconButton(
            tooltip: '消息与续费提醒',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => const NotificationsSheet(),
              ).then((_) => auth.refreshUnreadCount());
            },
            icon: Badge(
              isLabelVisible: auth.unreadCount > 0,
              label: Text('${auth.unreadCount}'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: () => openAccountAndAppearanceSheet(context, auth),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: cs.primaryContainer,
                        child: Text(
                          (auth.user?['name']?.toString() ?? '我').substring(0, 1),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ),
                      if (auth.roles.length > 1) ...[
                        const SizedBox(width: 6),
                        Text(
                          _roleLabel(auth.activeRole),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: cs.primary,
                          ),
                        ),
                        Icon(Icons.unfold_more_rounded, size: 16, color: cs.primary),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ];

        final appBar = AppBar(
          title: Text(screenTitle),
          actions: actions,
          bottom: widget.headerBottom != null
              ? PreferredSize(
                  preferredSize: const Size.fromHeight(54),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: widget.headerBottom!,
                    ),
                  ),
                )
              : null,
        );

        final bodyContent = IndexedStack(
          index: safeIndex,
          children: widget.tabs.map((t) => t.page).toList(),
        );

        // Material 3 Compact (< 600dp): Bottom NavigationBar
        if (width < 600) {
          return Scaffold(
            appBar: appBar,
            body: bodyContent,
            floatingActionButton: activeTab.fab,
            bottomNavigationBar: widget.tabs.length > 1
                ? NavigationBar(
                    selectedIndex: safeIndex,
                    onDestinationSelected: (i) => setState(() => _index = i),
                    destinations: widget.tabs
                        .map(
                          (t) => NavigationDestination(
                            icon: Badge(
                              isLabelVisible: t.badgeCount > 0,
                              label: Text('${t.badgeCount}'),
                              child: Icon(t.icon),
                            ),
                            selectedIcon: Badge(
                              isLabelVisible: t.badgeCount > 0,
                              label: Text('${t.badgeCount}'),
                              child: Icon(t.selectedIcon),
                            ),
                            label: t.label,
                          ),
                        )
                        .toList(),
                  )
                : null,
          );
        }

        // Material 3 Medium (600-899dp, tablet/landscape) & Expanded (>= 900dp, desktop)
        final isExtended = width >= 900;
        return Scaffold(
          appBar: appBar,
          floatingActionButton: activeTab.fab,
          body: Row(
            children: [
              if (widget.tabs.length > 1)
                NavigationRail(
                  extended: isExtended,
                  minExtendedWidth: 208,
                  backgroundColor: cs.surfaceContainerLow,
                  selectedIndex: safeIndex,
                  onDestinationSelected: (i) => setState(() => _index = i),
                  labelType: isExtended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.pool_rounded, color: cs.primary, size: 24),
                        if (isExtended) ...[
                          const SizedBox(width: 10),
                          Text(
                            widget.workspaceTitle,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: cs.onSurface,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  destinations: widget.tabs
                      .map(
                        (t) => NavigationRailDestination(
                          icon: Badge(
                            isLabelVisible: t.badgeCount > 0,
                            label: Text('${t.badgeCount}'),
                            child: Icon(t.icon),
                          ),
                          selectedIcon: Badge(
                            isLabelVisible: t.badgeCount > 0,
                            label: Text('${t.badgeCount}'),
                            child: Icon(t.selectedIcon),
                          ),
                          label: Text(t.label),
                        ),
                      )
                      .toList(),
                ),
              VerticalDivider(width: 1, color: cs.outlineVariant.withValues(alpha: 0.45)),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: bodyContent,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
