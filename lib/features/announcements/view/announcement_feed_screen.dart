import 'package:flutter/material.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/ui/academic_post_card.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/portal_tab.dart';

enum _AnnouncementScopeFilter {
  all('الكل'),
  department('إعلانات القسم'),
  university('تعميمات الجامعة'),
  recentWeek('آخر 7 أيام'),
  withAttachments('بمرفقات');

  const _AnnouncementScopeFilter(this.arabicLabel);
  final String arabicLabel;
}

enum _StaffBoardTab {
  all('الكل'),
  published('المنشورة'),
  pinned('المثبتة'),
  draftsAndArchived('المسودات والأرشيف');

  const _StaffBoardTab(this.arabicLabel);
  final String arabicLabel;
}

enum _AnnouncementRecencyGroup {
  recent48h('أحدث الأخبار والتحديثات'),
  thisWeek('خلال هذا الأسبوع'),
  earlier('أخبار وإعلانات سابقة');

  const _AnnouncementRecencyGroup(this.title);
  final String title;
}

/// Announcement feed styled 1:1 after Kotlin `AnnouncementFeedScreen.kt`:
/// teal summary hero card, interactive quick-stat pills, pill search bar,
/// type chips, collapsible scope/year filter card, pinned & recency sections.
class AnnouncementFeedScreen extends StatefulWidget {
  const AnnouncementFeedScreen({
    super.key,
    required this.profile,
    required this.announcementsState,
    required this.departments,
    required this.majors,
    required this.searchQuery,
    required this.selectedType,
    required this.onSearchChanged,
    required this.onTypeFilterChanged,
    required this.onPostTap,
    required this.onTogglePin,
    this.canCompose = false,
    this.onComposeTap,
    this.todayClassesCount = 0,
    this.activeTasksCount = 0,
    this.regulationsCount = 0,
    this.unreadNotificationsCount = 0,
    this.pendingStudentsCount = 0,
    this.onNavigateTab,
  });

  final UserProfile profile;
  final UiState<List<AcademicPost>> announcementsState;
  final List<Department> departments;
  final List<Major> majors;
  final String searchQuery;
  final AnnouncementType? selectedType;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<AnnouncementType?> onTypeFilterChanged;
  final ValueChanged<AcademicPost> onPostTap;
  final void Function(AcademicPost post, bool pinned) onTogglePin;
  final bool canCompose;
  final VoidCallback? onComposeTap;
  final int todayClassesCount;
  final int activeTasksCount;
  final int regulationsCount;
  final int unreadNotificationsCount;
  final int pendingStudentsCount;
  final ValueChanged<PortalTab>? onNavigateTab;

  @override
  State<AnnouncementFeedScreen> createState() => _AnnouncementFeedScreenState();
}

class _AnnouncementFeedScreenState extends State<AnnouncementFeedScreen> {
  late final TextEditingController _searchCtrl;
  _AnnouncementScopeFilter _scopeFilter = _AnnouncementScopeFilter.all;
  _StaffBoardTab _staffBoardTab = _StaffBoardTab.all;
  AcademicYear? _selectedYearFilter;
  bool _onlyTargetedToMyYear = false;
  bool _filtersExpanded = false;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(text: widget.searchQuery);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _activeDeptName() {
    final targetId = widget.profile.departmentId.isNotEmpty
        ? widget.profile.departmentId
        : (widget.profile.assignedDepartmentIds.isNotEmpty
            ? widget.profile.assignedDepartmentIds.first
            : '');
    for (final d in widget.departments) {
      if (d.id == targetId) return d.nameAr;
    }
    return 'القسم الأكاديمي';
  }

  List<AcademicPost> _filter(List<AcademicPost> posts, int nowMs) {
    const sevenDaysMs = 7 * 24 * 3600 * 1000;
    final q = widget.searchQuery.trim().toLowerCase();
    final isMgmt = widget.profile.isStaff || widget.profile.isFacultyMember;

    return posts.where((post) {
      final ts = post.publishedAtMillis ?? post.updatedAtMillis;
      if (widget.selectedType != null &&
          post.announcementType != widget.selectedType) {
        return false;
      }
      if (_selectedYearFilter != null &&
          post.academicYear != _selectedYearFilter) {
        return false;
      }
      if (isMgmt) {
        switch (_staffBoardTab) {
          case _StaffBoardTab.all:
            break;
          case _StaffBoardTab.published:
            if (post.status != PostStatus.published) return false;
          case _StaffBoardTab.pinned:
            if (!post.pinned) return false;
          case _StaffBoardTab.draftsAndArchived:
            if (post.status == PostStatus.published) return false;
        }
      }
      if (_scopeFilter == _AnnouncementScopeFilter.department &&
          post.scope != AcademicPostScope.department) {
        return false;
      }
      if (_scopeFilter == _AnnouncementScopeFilter.university &&
          post.scope != AcademicPostScope.university) {
        return false;
      }
      if (_scopeFilter == _AnnouncementScopeFilter.recentWeek &&
          (ts <= 0 || nowMs - ts > sevenDaysMs)) {
        return false;
      }
      if (_scopeFilter == _AnnouncementScopeFilter.withAttachments &&
          post.attachments.isEmpty) {
        return false;
      }
      if (_onlyTargetedToMyYear && !isMgmt) {
        final matches = post.academicYear == widget.profile.academicYear ||
            post.majorId == widget.profile.majorId ||
            (widget.profile.groupId.isNotEmpty &&
                post.groupId == widget.profile.groupId);
        if (!matches) return false;
      }
      if (q.isEmpty) return true;
      return post.title.toLowerCase().contains(q) ||
          post.content.toLowerCase().contains(q) ||
          post.courseCode.toLowerCase().contains(q);
    }).toList();
  }

  bool get _hasCustomFilters =>
      widget.searchQuery.trim().isNotEmpty ||
      widget.selectedType != null ||
      _scopeFilter != _AnnouncementScopeFilter.all ||
      _selectedYearFilter != null ||
      _onlyTargetedToMyYear;

  @override
  Widget build(BuildContext context) {
    final showStatusChip =
        widget.profile.isStaff || widget.profile.isFacultyMember;
    final isStudent = !showStatusChip;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    const sevenDaysMs = 7 * 24 * 3600 * 1000;
    const twoDaysMs = 48 * 3600 * 1000;
    final todayWeekday = WeekdayArabic.todayOrSaturday();
    final scheme = Theme.of(context).colorScheme;

    final allPosts = widget.announcementsState is UiSuccess<List<AcademicPost>>
        ? (widget.announcementsState as UiSuccess<List<AcademicPost>>).data
        : const <AcademicPost>[];
    final pinnedTotal = allPosts.where((p) => p.pinned).length;
    final recentWeekCount = allPosts.where((p) {
      final ts = p.publishedAtMillis ?? p.updatedAtMillis;
      return ts > 0 && nowMs - ts <= sevenDaysMs;
    }).length;
    final filtered = _filter(allPosts, nowMs);
    final pinned = filtered.where((p) => p.pinned).toList();
    final regular = filtered.where((p) => !p.pinned).toList();

    final grouped = <_AnnouncementRecencyGroup, List<AcademicPost>>{};
    for (final post in regular) {
      final ts = post.publishedAtMillis ?? post.updatedAtMillis;
      final age = ts > 0 ? (nowMs - ts).clamp(0, 1 << 60) : (1 << 60);
      final group = age <= twoDaysMs
          ? _AnnouncementRecencyGroup.recent48h
          : (age <= sevenDaysMs
              ? _AnnouncementRecencyGroup.thisWeek
              : _AnnouncementRecencyGroup.earlier);
      grouped.putIfAbsent(group, () => []).add(post);
    }

    return Stack(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              children: [
                _AnnouncementSummaryHeaderCard(
                  displayName: widget.profile.displayName,
                  deptName: _activeDeptName(),
                  totalCount: allPosts.length,
                  pinnedCount: pinnedTotal,
                  recentWeekCount: recentWeekCount,
                  isStudent: isStudent,
                  onlyTargetedToMyYear: _onlyTargetedToMyYear,
                  onToggleTargeted: (v) =>
                      setState(() => _onlyTargetedToMyYear = v),
                  onFilterRecentWeek: () => setState(() {
                    _scopeFilter =
                        _scopeFilter == _AnnouncementScopeFilter.recentWeek
                            ? _AnnouncementScopeFilter.all
                            : _AnnouncementScopeFilter.recentWeek;
                  }),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      InteractiveQuickStatPill(
                        icon: Icons.calendar_month_rounded,
                        label: 'حصص ${todayWeekday.arabicLabel}',
                        countText: '${widget.todayClassesCount}',
                        containerColor: scheme.primaryContainer,
                        contentColor: scheme.onPrimaryContainer,
                        onClick: () =>
                            widget.onNavigateTab?.call(PortalTab.schedule),
                      ),
                      const SizedBox(width: 10),
                      InteractiveQuickStatPill(
                        icon: Icons.assignment_rounded,
                        label: 'المهام النشطة',
                        countText: '${widget.activeTasksCount}',
                        containerColor: scheme.tertiaryContainer,
                        contentColor: scheme.onTertiaryContainer,
                        onClick: () =>
                            widget.onNavigateTab?.call(PortalTab.tasks),
                      ),
                      const SizedBox(width: 10),
                      InteractiveQuickStatPill(
                        icon: Icons.gavel_rounded,
                        label: 'اللوائح PDF',
                        countText: '${widget.regulationsCount}',
                        containerColor: scheme.secondaryContainer,
                        contentColor: scheme.onSecondaryContainer,
                        onClick: () =>
                            widget.onNavigateTab?.call(PortalTab.regulations),
                      ),
                      const SizedBox(width: 10),
                      if (widget.profile.isStaff)
                        InteractiveQuickStatPill(
                          icon: Icons.how_to_reg_rounded,
                          label: 'طلبات الاعتماد',
                          countText: '${widget.pendingStudentsCount}',
                          containerColor: scheme.surfaceContainerHighest,
                          contentColor: scheme.onSurfaceVariant,
                          onClick: () =>
                              widget.onNavigateTab?.call(PortalTab.admin),
                        )
                      else
                        InteractiveQuickStatPill(
                          icon: Icons.notifications_rounded,
                          label: 'تنبيهات جديدة',
                          countText: '${widget.unreadNotificationsCount}',
                          containerColor: scheme.surfaceContainerHighest,
                          contentColor: scheme.onSurfaceVariant,
                          onClick: () => widget.onNavigateTab
                              ?.call(PortalTab.notifications),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AcademicPillSearchBar(
                  controller: _searchCtrl,
                  onChanged: widget.onSearchChanged,
                  placeholderText: 'ابحث في إعلانات القسم...',
                  resultCountLabel: _hasCustomFilters ? '${filtered.length}' : null,
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        selected: widget.selectedType == null,
                        label: const Text('الكل'),
                        selectedColor: scheme.secondaryContainer,
                        onSelected: (_) => widget.onTypeFilterChanged(null),
                      ),
                      const SizedBox(width: 8),
                      for (final type in AnnouncementType.values) ...[
                        FilterChip(
                          avatar: Icon(type.icon, size: 16),
                          selected: widget.selectedType == type,
                          label: Text(type.arabicLabel),
                          selectedColor: scheme.secondaryContainer,
                          onSelected: (_) => widget.onTypeFilterChanged(
                            widget.selectedType == type ? null : type,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (showStatusChip) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _StaffBoardTab.values
                          .map(
                            (tab) => Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: FilterChip(
                                selected: _staffBoardTab == tab,
                                label: Text(tab.arabicLabel),
                                selectedColor: scheme.primaryContainer,
                                onSelected: (_) =>
                                    setState(() => _staffBoardTab = tab),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                _FilterAccordionCard(
                  expanded: _filtersExpanded,
                  onToggle: () =>
                      setState(() => _filtersExpanded = !_filtersExpanded),
                  scopeFilter: _scopeFilter,
                  onSelectScope: (s) => setState(() => _scopeFilter = s),
                  selectedYear: _selectedYearFilter,
                  onSelectYear: (y) => setState(() =>
                      _selectedYearFilter = _selectedYearFilter == y ? null : y),
                  hasCustomFilters: _hasCustomFilters,
                  onReset: () {
                    _searchCtrl.clear();
                    widget.onSearchChanged('');
                    widget.onTypeFilterChanged(null);
                    setState(() {
                      _scopeFilter = _AnnouncementScopeFilter.all;
                      _selectedYearFilter = null;
                      _onlyTargetedToMyYear = false;
                    });
                  },
                ),
                const SizedBox(height: 12),
                if (widget.announcementsState
                    is UiLoading<List<AcademicPost>>)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (widget.announcementsState
                    is UiError<List<AcademicPost>>)
                  EmptyAcademicState(
                    icon: Icons.error_outline_rounded,
                    title: 'تعذر تحميل الإعلانات',
                    subtitle: (widget.announcementsState
                            as UiError<List<AcademicPost>>)
                        .message,
                  )
                else if (filtered.isEmpty)
                  const EmptyAcademicState(
                    icon: Icons.campaign_outlined,
                    title: 'لا توجد إعلانات مطابقة',
                    subtitle: 'سيتم عرض أخبار وتحديثات القسم هنا فور نشرها.',
                  )
                else ...[
                  if (pinned.isNotEmpty) ...[
                    _SectionHeader(
                      title: 'إعلانات مثبتة',
                      count: pinned.length,
                    ),
                    const SizedBox(height: 6),
                    for (final post in pinned) ...[
                      _buildPostCard(post, showStatusChip),
                      const SizedBox(height: 10),
                    ],
                  ],
                  for (final entry in grouped.entries) ...[
                    _SectionHeader(
                      title: entry.key.title,
                      count: entry.value.length,
                    ),
                    const SizedBox(height: 6),
                    for (final post in entry.value) ...[
                      _buildPostCard(post, showStatusChip),
                      const SizedBox(height: 10),
                    ],
                  ],
                ],
              ],
            ),
          ),
        ),
        if (widget.canCompose && widget.onComposeTap != null)
          PositionedDirectional(
            end: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              key: const Key('compose_announcement_fab'),
              onPressed: widget.onComposeTap,
              icon: const Icon(Icons.add_rounded),
              label: const Text('نشر إعلان'),
            ),
          ),
      ],
    );
  }

  Widget _buildPostCard(AcademicPost post, bool showStatusChip) {
    final canManage = widget.profile.isSystemAdmin ||
        widget.profile.canManageCourse(post.departmentId, post.courseCode);
    final card = AcademicPostCard(
      post: post,
      departments: widget.departments,
      majors: widget.majors,
      showStatusChip: showStatusChip,
      onTap: () => widget.onPostTap(post),
    );
    if (!canManage) return card;
    return Stack(
      children: [
        card,
        PositionedDirectional(
          bottom: 4,
          end: 4,
          child: IconButton(
            tooltip: post.pinned ? 'إلغاء التثبيت' : 'تثبيت الإعلان',
            icon: Icon(
              post.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              color: post.pinned
                  ? Theme.of(context).colorScheme.secondary
                  : null,
            ),
            onPressed: () => widget.onTogglePin(post, !post.pinned),
          ),
        ),
      ],
    );
  }
}

class _AnnouncementSummaryHeaderCard extends StatelessWidget {
  const _AnnouncementSummaryHeaderCard({
    required this.displayName,
    required this.deptName,
    required this.totalCount,
    required this.pinnedCount,
    required this.recentWeekCount,
    required this.isStudent,
    required this.onlyTargetedToMyYear,
    required this.onToggleTargeted,
    required this.onFilterRecentWeek,
  });

  final String displayName;
  final String deptName;
  final int totalCount;
  final int pinnedCount;
  final int recentWeekCount;
  final bool isStudent;
  final bool onlyTargetedToMyYear;
  final ValueChanged<bool> onToggleTargeted;
  final VoidCallback onFilterRecentWeek;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: [scheme.primary, scheme.primary.withValues(alpha: 0.84)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'لوحة أخبار وتحديثات القسم',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'مرحبًا $displayName • $deptName • $totalCount إعلانات ($pinnedCount مثبت)',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: scheme.secondary,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onFilterRecentWeek,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Column(
                      children: [
                        Text(
                          'هذا الأسبوع',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '$recentWeekCount خبر',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (isStudent) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _HeroTogglePill(
                  label: 'كل إعلانات القسم',
                  selected: !onlyTargetedToMyYear,
                  onTap: () => onToggleTargeted(false),
                ),
                _HeroTogglePill(
                  label: 'المخصصة لسنتي وتخصصي',
                  selected: onlyTargetedToMyYear,
                  onTap: () => onToggleTargeted(true),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroTogglePill extends StatelessWidget {
  const _HeroTogglePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Material(
      color: selected ? Colors.white : Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(50),
      child: InkWell(
        borderRadius: BorderRadius.circular(50),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(Icons.check_rounded, size: 16, color: primary),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected ? primary : Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterAccordionCard extends StatelessWidget {
  const _FilterAccordionCard({
    required this.expanded,
    required this.onToggle,
    required this.scopeFilter,
    required this.onSelectScope,
    required this.selectedYear,
    required this.onSelectYear,
    required this.hasCustomFilters,
    required this.onReset,
  });

  final bool expanded;
  final VoidCallback onToggle;
  final _AnnouncementScopeFilter scopeFilter;
  final ValueChanged<_AnnouncementScopeFilter> onSelectScope;
  final AcademicYear? selectedYear;
  final ValueChanged<AcademicYear> onSelectYear;
  final bool hasCustomFilters;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: theme.colorScheme.outline.withValues(alpha: 0.45),
        ),
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: onToggle,
                child: Row(
                  children: [
                    Icon(
                      Icons.filter_list_rounded,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تصفية حسب النطاق والسنة الدراسية',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (hasCustomFilters)
                      TextButton.icon(
                        onPressed: onReset,
                        icon: const Icon(Icons.clear_rounded, size: 16),
                        label: const Text('مسح'),
                      ),
                    Icon(
                      expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              if (expanded) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _AnnouncementScopeFilter.values
                          .map(
                            (f) => Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: FilterChip(
                                selected: scopeFilter == f,
                                label: Text(f.arabicLabel),
                                onSelected: (_) => onSelectScope(f),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: AcademicYear.values
                          .map(
                            (y) => Padding(
                              padding: const EdgeInsetsDirectional.only(end: 8),
                              child: FilterChip(
                                selected: selectedYear == y,
                                label: Text(y.arabicLabel),
                                onSelected: (_) => onSelectYear(y),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary,
            ),
          ),
          Text(
            '$count إعلان',
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
