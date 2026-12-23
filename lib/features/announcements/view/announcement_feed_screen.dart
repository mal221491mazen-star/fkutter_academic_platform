import 'package:flutter/material.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/ui/academic_post_card.dart';
import '../../../core/ui/design_components.dart';

/// Announcement feed with search, type filter chips, pinned badges, and composer FAB.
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

  @override
  State<AnnouncementFeedScreen> createState() => _AnnouncementFeedScreenState();
}

class _AnnouncementFeedScreenState extends State<AnnouncementFeedScreen> {
  late final TextEditingController _searchCtrl;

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

  List<AcademicPost> _filter(List<AcademicPost> posts) {
    final q = widget.searchQuery.trim().toLowerCase();
    return posts.where((post) {
      if (widget.selectedType != null &&
          post.announcementType != widget.selectedType) {
        return false;
      }
      if (q.isEmpty) return true;
      return post.title.toLowerCase().contains(q) ||
          post.content.toLowerCase().contains(q) ||
          post.courseCode.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final showStatusChip = widget.profile.isStaff ||
        widget.profile.isFacultyMember;

    return Stack(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: AcademicPillSearchBar(
                    controller: _searchCtrl,
                    onChanged: widget.onSearchChanged,
                    placeholderText: 'ابحث في إعلانات القسم...',
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      FilterChip(
                        selected: widget.selectedType == null,
                        label: const Text('الكل'),
                        onSelected: (_) => widget.onTypeFilterChanged(null),
                      ),
                      const SizedBox(width: 8),
                      for (final type in AnnouncementType.values) ...[
                        FilterChip(
                          selected: widget.selectedType == type,
                          label: Text(type.arabicLabel),
                          onSelected: (_) => widget.onTypeFilterChanged(
                            widget.selectedType == type ? null : type,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: switch (widget.announcementsState) {
                    UiLoading<List<AcademicPost>>() => const Center(
                        child: CircularProgressIndicator(),
                      ),
                    UiError<List<AcademicPost>>(:final message) => Center(
                        child: EmptyAcademicState(
                          icon: Icons.campaign_outlined,
                          title: 'تعذر تحميل الإعلانات',
                          subtitle: message,
                        ),
                      ),
                    UiSuccess<List<AcademicPost>>(:final data) => () {
                        final filtered = _filter(data);
                        if (filtered.isEmpty) {
                          return const Center(
                            child: EmptyAcademicState(
                              icon: Icons.campaign_outlined,
                              title: 'لا توجد إعلانات مطابقة',
                              subtitle:
                                  'ستظهر هنا الإعلانات والتعاميم الأكاديمية الموجهة لقسمك ومجموعتك.',
                            ),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final post = filtered[index];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (post.pinned ||
                                    post.announcementType !=
                                        AnnouncementType.generalNews)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 6),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        if (post.pinned)
                                          const PinnedAnnouncementBadge(),
                                        AnnouncementTypeBadge(
                                          type: post.announcementType,
                                        ),
                                      ],
                                    ),
                                  ),
                                AcademicPostCard(
                                  post: post,
                                  departments: widget.departments,
                                  majors: widget.majors,
                                  showStatusChip: showStatusChip,
                                  onTap: () => widget.onPostTap(post),
                                ),
                              ],
                            );
                          },
                        );
                      }(),
                  },
                ),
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
              label: const Text('إعلان جديد'),
            ),
          ),
      ],
    );
  }
}
