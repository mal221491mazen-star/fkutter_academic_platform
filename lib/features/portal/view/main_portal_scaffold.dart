import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app_container.dart';
import '../../../core/config/network_connectivity_observer.dart';
import '../../../core/model/batch_commit_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/portal_tab.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../controller/portal_controller.dart';

/// Adaptive Main Portal Shell mirroring Kotlin `MainPortalScaffold.kt`.
/// Phone (< 840 px): bottom `NavigationBar`. Tablet/Wide (>= 840 px): `NavigationRail`.
/// Tab views for Phases 3–6 currently render structured placeholders so navigation,
/// role gating, offline banner, and deep-link tab routing are already testable.
class MainPortalHost extends StatefulWidget {
  const MainPortalHost({
    super.key,
    required this.session,
    required this.initialProfile,
    required this.appContainer,
    this.initialTabToOpen,
    this.onConsumedInitialTab,
    this.unreadNotificationsCount = 0,
    this.isOnlineStream,
  });

  final AuthUserSession session;
  final UserProfile initialProfile;
  final AppContainer appContainer;
  final PortalTab? initialTabToOpen;
  final VoidCallback? onConsumedInitialTab;
  final int unreadNotificationsCount;
  final Stream<bool>? isOnlineStream;

  @override
  State<MainPortalHost> createState() => _MainPortalHostState();
}

class _MainPortalHostState extends State<MainPortalHost> {
  late final PortalController _portalController;
  late PortalTab _currentTab;
  StreamSubscription<bool>? _connectivitySub;
  bool _isOnline = true;

  @override
  void initState() {
    super.initState();
    _portalController = PortalController(
      initialProfile: widget.initialProfile,
      portalModel: widget.appContainer.portalModel,
    );
    _currentTab = widget.initialTabToOpen ?? PortalTab.feed;
    if (widget.initialTabToOpen != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onConsumedInitialTab?.call();
      });
    }
    _connectivitySub =
        (widget.isOnlineStream ?? NetworkConnectivityObserver.observeIsOnline())
            .listen((online) {
      if (mounted && _isOnline != online) {
        setState(() => _isOnline = online);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MainPortalHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabToOpen != null &&
        widget.initialTabToOpen != oldWidget.initialTabToOpen) {
      _currentTab = widget.initialTabToOpen!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onConsumedInitialTab?.call();
      });
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    _portalController.dispose();
    super.dispose();
  }

  List<PortalTab> _bottomTabs(UserProfile profile) => profile.isStaff
      ? const [
          PortalTab.feed,
          PortalTab.schedule,
          PortalTab.tasks,
          PortalTab.regulations,
          PortalTab.admin,
        ]
      : const [
          PortalTab.feed,
          PortalTab.schedule,
          PortalTab.tasks,
          PortalTab.regulations,
          PortalTab.profile,
        ];

  List<PortalTab> _railTabs(UserProfile profile) => profile.isStaff
      ? const [
          PortalTab.feed,
          PortalTab.schedule,
          PortalTab.tasks,
          PortalTab.regulations,
          PortalTab.notifications,
          PortalTab.admin,
          PortalTab.profile,
        ]
      : const [
          PortalTab.feed,
          PortalTab.schedule,
          PortalTab.tasks,
          PortalTab.regulations,
          PortalTab.notifications,
          PortalTab.profile,
        ];

  String _titleForTab(PortalTab tab, UserProfile profile) => switch (tab) {
        PortalTab.feed => 'إعلانات القسم',
        PortalTab.schedule => 'جدول المحاضرات',
        PortalTab.tasks => 'المهام والواجبات',
        PortalTab.regulations => 'اللوائح الأكاديمية',
        PortalTab.notifications => 'التنبيهات',
        PortalTab.admin =>
          profile.isDean ? 'إشراف الكلية والأقسام' : 'إدارة القسم',
        PortalTab.profile => 'الملف الأكاديمي',
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _portalController,
      builder: (context, _) {
        final profile = _portalController.profile;
        final bottomTabs = _bottomTabs(profile);
        final railTabs = _railTabs(profile);

        return LayoutBuilder(
          builder: (context, constraints) {
            final useRail = constraints.maxWidth >= 840;
            final bottomIndex = bottomTabs.indexOf(_currentTab);
            final railIndex = railTabs.indexOf(_currentTab);

            final bodyContent = Column(
              children: [
                if (!_isOnline) const _OfflineBanner(),
                Expanded(
                  child: _PortalTabPlaceholder(
                    tab: _currentTab,
                    profile: profile,
                    onSignOut: widget.appContainer.authModel.signOut,
                  ),
                ),
              ],
            );

            return Scaffold(
              appBar: AppBar(
                title: Text(
                  _titleForTab(_currentTab, profile),
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  if (!useRail) ...[
                    IconButton(
                      tooltip: 'التنبيهات',
                      onPressed: () =>
                          setState(() => _currentTab = PortalTab.notifications),
                      icon: Badge(
                        isLabelVisible: widget.unreadNotificationsCount > 0,
                        label: Text('${widget.unreadNotificationsCount}'),
                        child: const Icon(Icons.notifications_rounded),
                      ),
                    ),
                    if (profile.isStaff)
                      IconButton(
                        tooltip: 'حسابي',
                        onPressed: () =>
                            setState(() => _currentTab = PortalTab.profile),
                        icon: const Icon(Icons.person_rounded),
                      ),
                  ],
                ],
              ),
              body: useRail
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: railIndex >= 0 ? railIndex : 0,
                          labelType: NavigationRailLabelType.all,
                          onDestinationSelected: (idx) =>
                              setState(() => _currentTab = railTabs[idx]),
                          destinations: railTabs
                              .map(
                                (tab) => NavigationRailDestination(
                                  icon: Icon(tab.unselectedIcon),
                                  selectedIcon: Icon(tab.selectedIcon),
                                  label: Text(tab.label),
                                ),
                              )
                              .toList(),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(child: bodyContent),
                      ],
                    )
                  : bodyContent,
              bottomNavigationBar: useRail
                  ? null
                  : NavigationBar(
                      selectedIndex: bottomIndex >= 0 ? bottomIndex : 0,
                      onDestinationSelected: (idx) =>
                          setState(() => _currentTab = bottomTabs[idx]),
                      destinations: bottomTabs
                          .map(
                            (tab) => NavigationDestination(
                              icon: Icon(tab.unselectedIcon),
                              selectedIcon: Icon(tab.selectedIcon),
                              label: tab.label,
                            ),
                          )
                          .toList(),
                    ),
            );
          },
        );
      },
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('offline_banner'),
      width: double.infinity,
      color: AppColors.statusPendingBg,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: AppColors.statusPendingFg,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'أنت غير متصل بالإنترنت حاليًا — يتم عرض آخر البيانات المخزنة محليًا',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.statusPendingFg,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PortalTabPlaceholder extends StatelessWidget {
  const _PortalTabPlaceholder({
    required this.tab,
    required this.profile,
    required this.onSignOut,
  });

  final PortalTab tab;
  final UserProfile profile;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    final subtitle = switch (tab) {
      PortalTab.feed ||
      PortalTab.notifications ||
      PortalTab.profile =>
        'سيتم استكمال هذه الشاشة في المرحلة 3 (${profile.role.arabicLabel}).',
      PortalTab.tasks ||
      PortalTab.regulations =>
        'سيتم استكمال هذه الشاشة في المرحلة 4.',
      PortalTab.schedule => 'سيتم استكمال جدول المحاضرات والاستيراد في المرحلة 5.',
      PortalTab.admin => 'سيتم استكمال لوحة الإدارة والعميد في المرحلة 6.',
    };

    return Center(
      child: EmptyAcademicState(
        icon: tab.selectedIcon,
        title: tab.label,
        subtitle: subtitle,
        action: tab == PortalTab.profile
            ? OutlinedButton.icon(
                onPressed: onSignOut,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('تسجيل الخروج'),
              )
            : null,
      ),
    );
  }
}
