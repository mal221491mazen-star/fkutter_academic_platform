import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app_container.dart';
import '../../../core/config/network_connectivity_observer.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/batch_commit_models.dart';
import '../../../core/model/notification_and_audit_models.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/ui/portal_tab.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../../announcements/controller/announcements_controller.dart';
import '../../announcements/view/announcement_feed_screen.dart';
import '../../announcements/view/post_detail_and_editor_screens.dart';
import '../../governance/controller/governance_controller.dart';
import '../../governance/view/admin_management_screen.dart';
import '../../governance/view/dean_dashboard_screen.dart';
import '../../notifications/controller/notifications_controller.dart';
import '../../notifications/view/notifications_screen.dart';
import '../../profile/controller/profile_controller.dart';
import '../../profile/view/profile_screen.dart';
import '../../regulations/controller/regulations_controller.dart';
import '../../regulations/model/regulation_document.dart';
import '../../regulations/view/regulations_screen.dart';
import '../../schedule/controller/schedule_controller.dart';
import '../../schedule/model/course_schedule_entry.dart';
import '../../schedule/view/schedule_screen.dart';
import '../../tasks/controller/tasks_controller.dart';
import '../../tasks/model/academic_task.dart';
import '../../tasks/view/tasks_screen.dart';
import '../controller/portal_controller.dart';
import '../model/governance_report_exporter.dart';

/// Adaptive Main Portal Shell mirroring Kotlin `MainPortalScaffold.kt`.
/// Phone (< 840 px): bottom `NavigationBar`. Tablet/Wide (>= 840 px): `NavigationRail`.
class MainPortalHost extends StatefulWidget {
  const MainPortalHost({
    super.key,
    required this.session,
    required this.initialProfile,
    required this.appContainer,
    this.initialTabToOpen,
    this.onConsumedInitialTab,
    this.isOnlineStream,
  });

  final AuthUserSession session;
  final UserProfile initialProfile;
  final AppContainer appContainer;
  final PortalTab? initialTabToOpen;
  final VoidCallback? onConsumedInitialTab;
  final Stream<bool>? isOnlineStream;

  @override
  State<MainPortalHost> createState() => _MainPortalHostState();
}

class _MainPortalHostState extends State<MainPortalHost> {
  late final PortalController _portalController;
  late final NotificationsController _notificationsController;
  late final AnnouncementsController _announcementsController;
  late final ProfileController _profileController;
  late final TasksController _tasksController;
  late final RegulationsController _regulationsController;
  late final ScheduleController _scheduleController;
  late final GovernanceController _governanceController;

  late PortalTab _currentTab;
  AcademicPost? _activeDetailPost;
  bool _isComposing = false;
  bool _showDeanDashboard = false;
  AcademicPost? _editingPost;
  StreamSubscription<bool>? _connectivitySub;
  bool _isOnline = true;

  @override
  void initState() {
    super.initState();
    _portalController = PortalController(
      initialProfile: widget.initialProfile,
      portalModel: widget.appContainer.portalModel,
    );
    final initialDept = _portalController.selectedManagementDeptId;
    _notificationsController = NotificationsController(
      initialProfile: widget.initialProfile,
      initialDeptId: initialDept,
      notificationsModel: widget.appContainer.notificationsModel,
      onFeedback: _showSnack,
    );
    _announcementsController = AnnouncementsController(
      initialProfile: widget.initialProfile,
      initialDeptId: initialDept,
      announcementsModel: widget.appContainer.announcementsModel,
      onFeedback: _showSnack,
    );
    _profileController = ProfileController(
      initialProfile: widget.initialProfile,
      profileModel: widget.appContainer.profileModel,
      onFeedback: _showSnack,
    );
    _tasksController = TasksController(
      initialProfile: widget.initialProfile,
      initialDeptId: initialDept,
      tasksModel: widget.appContainer.tasksModel,
      onFeedback: _showSnack,
    );
    _regulationsController = RegulationsController(
      initialProfile: widget.initialProfile,
      regulationsModel: widget.appContainer.regulationsModel,
      onFeedback: _showSnack,
    );
    _governanceController = GovernanceController(
      initialProfile: widget.initialProfile,
      initialDeptId: initialDept,
      governanceModel: widget.appContainer.governanceModel,
      onFeedback: _showSnack,
    );
    _scheduleController = ScheduleController(
      initialProfile: widget.initialProfile,
      initialDeptId: initialDept,
      scheduleModel: widget.appContainer.scheduleModel,
      onFeedback: _showSnack,
      approvedUsersProvider: () {
        final s = _governanceController.usersState;
        return s is UiSuccess<List<UserProfile>> ? s.data : const [];
      },
      departmentRosterProvider: () {
        final s = _governanceController.rosterState;
        return s is UiSuccess<List<StudentRosterEntry>> ? s.data : const [];
      },
    );
    _portalController.addListener(_syncScopes);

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

  void _syncScopes() {
    final p = _portalController.profile;
    final dept = _portalController.selectedManagementDeptId;
    _notificationsController.updateScope(p, dept);
    _announcementsController.updateScope(p, dept);
    _profileController.updateProfile(p);
    _tasksController.updateScope(p, dept);
    _regulationsController.updateProfile(p);
    _scheduleController.updateScope(p, dept);
    _governanceController.updateScope(p, dept);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
    _portalController.removeListener(_syncScopes);
    _notificationsController.dispose();
    _announcementsController.dispose();
    _profileController.dispose();
    _tasksController.dispose();
    _regulationsController.dispose();
    _scheduleController.dispose();
    _governanceController.dispose();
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

  Future<void> _exportCsv() async {
    try {
      final postsState = _announcementsController.postsState;
      final posts = postsState is UiSuccess<List<AcademicPost>>
          ? postsState.data
          : const <AcademicPost>[];
      final tasksState = _tasksController.tasksState;
      final taskRows = tasksState is UiSuccess<List<AcademicTask>>
          ? tasksState.data
              .map(
                (t) => TaskReportItem(
                  id: t.id,
                  departmentId: t.departmentId,
                  courseCode: t.courseCode,
                  courseName: t.courseName,
                  title: t.title,
                  taskTypeLabel: t.taskType.arabicLabel,
                  priorityLabel: t.priority.arabicLabel,
                  points: t.points,
                  active: t.active,
                ),
              )
              .toList()
          : const <TaskReportItem>[];
      final completedIds = tasksState is UiSuccess<List<AcademicTask>>
          ? tasksState.data.where((t) => t.completed).map((t) => t.id).toSet()
          : const <String>{};
      final regsState = _regulationsController.regulationsState;
      final regRows = regsState is UiSuccess<List<RegulationDocument>>
          ? regsState.data
              .map(
                (r) => RegulationReportItem(
                  departmentId: r.departmentId,
                  active: r.active,
                ),
              )
              .toList()
          : const <RegulationReportItem>[];
      final schedState = _scheduleController.schedulesState;
      final schedRows = schedState is UiSuccess<List<CourseScheduleEntry>>
          ? schedState.data
              .map(
                (s) => ScheduleReportItem(
                  departmentId: s.departmentId,
                  dayLabel: s.dayOfWeek.arabicLabel,
                  startTime: s.startTime,
                  endTime: s.endTime,
                  courseCode: s.courseCode,
                  courseName: s.courseName,
                  room: s.room,
                  sessionTypeLabel: s.sessionType.arabicLabel,
                  active: s.active,
                ),
              )
              .toList()
          : const <ScheduleReportItem>[];
      final usersState = _governanceController.usersState;
      final userRows = usersState is UiSuccess<List<UserProfile>>
          ? usersState.data
          : const <UserProfile>[];
      final csv = GovernanceReportExporter.buildRoleScopedCsv(
        actor: _portalController.profile,
        departments: _portalController.departments,
        users: userRows,
        posts: posts,
        tasks: taskRows,
        schedules: schedRows,
        regulations: regRows,
        completedTaskIds: completedIds,
      );
      final dir = await getTemporaryDirectory();
      final name =
          'academic_summary_${_portalController.profile.role.wireName.toLowerCase()}.csv';
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      await file.writeAsString(csv);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          subject: 'تقرير ملخص أكاديمي',
        ),
      );
    } catch (e) {
      _showSnack('تعذر تصدير التقرير: $e');
    }
  }

  Future<void> _handleNotificationTap(TargetedNotification notif) async {
    unawaited(_notificationsController.markNotificationRead(notif.id));
    if (notif.category == PostCategory.schedule) {
      setState(() => _currentTab = PortalTab.schedule);
      return;
    }
    if (notif.category == PostCategory.task) {
      setState(() => _currentTab = PortalTab.tasks);
      return;
    }
    if (notif.category == PostCategory.regulation) {
      setState(() => _currentTab = PortalTab.regulations);
      return;
    }
    if (notif.postId.trim().isNotEmpty) {
      final post = await _announcementsController.getPostById(notif.postId);
      if (post != null && mounted) {
        setState(() => _activeDetailPost = post);
        return;
      }
    }
    setState(() => _currentTab = PortalTab.feed);
  }

  bool _canCompose(UserProfile profile) =>
      profile.isSystemAdmin ||
      profile.isDepartmentHead ||
      (profile.isDean &&
          profile.canManageContentAndSchedules &&
          profile.hasActiveDelegation()) ||
      (profile.isFacultyMember && profile.assignedCourseCodes.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _portalController,
        _notificationsController,
        _announcementsController,
        _profileController,
        _tasksController,
        _regulationsController,
        _scheduleController,
        _governanceController,
      ]),
      builder: (context, _) {
        final profile = _portalController.profile;

        if (_isComposing) {
          return AnnouncementComposerScreen(
            existingPost: _editingPost,
            profile: profile,
            departments: _portalController.departments,
            majors: _portalController.majors,
            studyGroups: _portalController.studyGroups,
            defaultDepartmentId: _portalController.selectedManagementDeptId,
            isBusy: _announcementsController.isBusy,
            uploadProgress: _announcementsController.uploadProgress,
            onBack: () => setState(() {
              _isComposing = false;
              _editingPost = null;
            }),
            onFeedback: _showSnack,
            onSave: ({
              existingPost,
              required title,
              required content,
              required announcementType,
              required pinned,
              required status,
              required collegeId,
              required departmentId,
              required majorId,
              required groupId,
              required academicYear,
              required attachments,
              required notifyAudience,
              required scope,
              required courseCode,
              required isSharedCourse,
            }) {
              _announcementsController.savePost(
                existingPost: existingPost,
                title: title,
                content: content,
                category: PostCategory.announcement,
                status: status,
                collegeId: collegeId,
                departmentId: departmentId,
                majorId: majorId,
                groupId: groupId,
                academicYear: academicYear,
                attachments: attachments,
                notifyAudience: notifyAudience,
                pinned: pinned,
                announcementType: announcementType,
                scope: scope,
                courseCode: courseCode,
                isSharedCourse: isSharedCourse,
                onSaved: (_) {
                  if (mounted) {
                    setState(() {
                      _isComposing = false;
                      _editingPost = null;
                    });
                  }
                },
              );
            },
          );
        }

        if (_showDeanDashboard) {
          return DeanDashboardScreen(
            profile: profile,
            departments: _portalController.departments,
            selectedDeptId: _portalController.selectedManagementDeptId,
            usersState: _governanceController.usersState,
            rosterState: _governanceController.rosterState,
            schedulesState: _scheduleController.schedulesState,
            postsState: _announcementsController.postsState,
            importBatchesState: _governanceController.batchesState,
            affiliationRequestsState: _governanceController.requestsState,
            onSelectDepartment: _portalController.selectManagementDepartment,
            onManageRole: (_) => setState(() {
              _showDeanDashboard = false;
              _currentTab = PortalTab.admin;
            }),
            onExportCsv: _exportCsv,
            onBack: () => setState(() => _showDeanDashboard = false),
          );
        }

        if (_activeDetailPost != null) {
          final currentDetail = _activeDetailPost!;
          return PostDetailScreen(
            post: currentDetail,
            profile: profile,
            departments: _portalController.departments,
            majors: _portalController.majors,
            onBack: () => setState(() => _activeDetailPost = null),
            onFeedback: _showSnack,
            onEdit: () => setState(() {
              _editingPost = currentDetail;
              _activeDetailPost = null;
              _isComposing = true;
            }),
            onTogglePin: (pinned) async {
              await _announcementsController.toggleAnnouncementPinned(
                currentDetail,
                pinned,
              );
              if (mounted) setState(() => _activeDetailPost = null);
            },
            onChangeStatus: (status, notify) async {
              await _announcementsController.changePostStatus(
                currentDetail,
                status,
                sendNotification: notify,
              );
              if (mounted) setState(() => _activeDetailPost = null);
            },
          );
        }

        final bottomTabs = _bottomTabs(profile);
        final railTabs = _railTabs(profile);
        final unreadCount = _notificationsController.unreadCount;

        return LayoutBuilder(
          builder: (context, constraints) {
            final useRail = constraints.maxWidth >= 840;
            final bottomIndex = bottomTabs.indexOf(_currentTab);
            final railIndex = railTabs.indexOf(_currentTab);

            final tabView = switch (_currentTab) {
              PortalTab.feed => AnnouncementFeedScreen(
                  profile: profile,
                  announcementsState:
                      _announcementsController.announcementsState,
                  departments: _portalController.departments,
                  majors: _portalController.majors,
                  searchQuery: _announcementsController.searchQuery,
                  selectedType: _announcementsController.selectedTypeFilter,
                  onSearchChanged: _announcementsController.updateSearchQuery,
                  onTypeFilterChanged:
                      _announcementsController.selectTypeFilter,
                  onPostTap: (post) =>
                      setState(() => _activeDetailPost = post),
                  onTogglePin: _announcementsController.toggleAnnouncementPinned,
                  canCompose: _canCompose(profile),
                  onComposeTap: () => setState(() {
                    _editingPost = null;
                    _isComposing = true;
                  }),
                  todayClassesCount: _scheduleController.schedulesState
                          is UiSuccess<List<CourseScheduleEntry>>
                      ? (_scheduleController.schedulesState
                              as UiSuccess<List<CourseScheduleEntry>>)
                          .data
                          .where(
                            (e) =>
                                e.dayOfWeek == WeekdayArabic.todayOrSaturday(),
                          )
                          .length
                      : 0,
                  activeTasksCount:
                      _tasksController.tasksState is UiSuccess<List<AcademicTask>>
                          ? (_tasksController.tasksState
                                  as UiSuccess<List<AcademicTask>>)
                              .data
                              .where((t) => t.active && !t.completed)
                              .length
                          : 0,
                  regulationsCount: _regulationsController.regulationsState
                          is UiSuccess<List<RegulationDocument>>
                      ? (_regulationsController.regulationsState
                              as UiSuccess<List<RegulationDocument>>)
                          .data
                          .where((r) => r.active)
                          .length
                      : 0,
                  unreadNotificationsCount: unreadCount,
                  pendingStudentsCount:
                      _governanceController.usersState is UiSuccess<List<UserProfile>>
                          ? (_governanceController.usersState
                                  as UiSuccess<List<UserProfile>>)
                              .data
                              .where(
                                (u) =>
                                    u.verificationStatus ==
                                    VerificationStatus.pending,
                              )
                              .length
                          : 0,
                  onNavigateTab: (tab) => setState(() => _currentTab = tab),
                ),
              PortalTab.schedule => ScheduleScreen(
                  profile: profile,
                  controller: _scheduleController,
                  departments: _portalController.departments,
                  majors: _portalController.majors,
                  studyGroups: _portalController.studyGroups,
                  onFeedback: _showSnack,
                ),
              PortalTab.tasks => TasksScreen(
                  profile: profile,
                  tasksState: _tasksController.tasksState,
                  departments: _portalController.departments,
                  majors: _portalController.majors,
                  studyGroups: _portalController.studyGroups,
                  remindersEnabled: _tasksController.remindersEnabled,
                  isBusy: _tasksController.isBusy,
                  onToggleCompleted: _tasksController.toggleTaskCompleted,
                  onToggleReminders: _tasksController.toggleReminders,
                  onSaveTask: _tasksController.saveTask,
                  onDeleteTask: _tasksController.deleteTask,
                  onFeedback: _showSnack,
                ),
              PortalTab.regulations => RegulationsScreen(
                  profile: profile,
                  regulationsState: _regulationsController.regulationsState,
                  departments: _portalController.departments,
                  cloudStorageModel: widget.appContainer.cloudStorageModel,
                  onDeleteRegulation: _regulationsController.deleteRegulation,
                  onRecordOpened: _regulationsController.recordOpened,
                  onFeedback: _showSnack,
                ),
              PortalTab.notifications => NotificationsScreen(
                  notificationsState:
                      _notificationsController.notificationsState,
                  onNotificationTap: _handleNotificationTap,
                  onMarkAllRead:
                      _notificationsController.markAllNotificationsRead,
                ),
              PortalTab.admin => AdminManagementScreen(
                  profile: profile,
                  controller: _governanceController,
                  colleges: _portalController.colleges,
                  departments: _portalController.departments,
                  majors: _portalController.majors,
                  studyGroups: _portalController.studyGroups,
                  onSelectDepartment:
                      _portalController.selectManagementDepartment,
                  onOpenDeanDashboard: () =>
                      setState(() => _showDeanDashboard = true),
                  onFeedback: _showSnack,
                ),
              PortalTab.profile => ProfileScreen(
                  profile: profile,
                  email: widget.session.email,
                  colleges: _portalController.colleges,
                  departments: _portalController.departments,
                  majors: _portalController.majors,
                  studyGroups: _portalController.studyGroups,
                  affiliationRequests: _profileController.myRequests,
                  isBusy: _profileController.isBusy,
                  onToggleNotifications:
                      _profileController.toggleNotificationsEnabled,
                  onSubmitAffiliationChangeRequest:
                      _profileController.submitAffiliationChangeRequest,
                  onExportCsv: _exportCsv,
                  onSignOut: _profileController.signOut,
                ),
            };

            final bodyContent = Column(
              children: [
                if (!_isOnline) const _OfflineBanner(),
                Expanded(child: tabView),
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
                        isLabelVisible: unreadCount > 0,
                        label: Text('$unreadCount'),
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
                                  icon: tab == PortalTab.notifications &&
                                          unreadCount > 0
                                      ? Badge(
                                          label: Text('$unreadCount'),
                                          child: Icon(tab.unselectedIcon),
                                        )
                                      : Icon(tab.unselectedIcon),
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
