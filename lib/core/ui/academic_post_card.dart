import 'package:flutter/material.dart';

import '../model/academic_catalog_models.dart';
import '../model/academic_enums.dart';
import '../model/academic_post.dart';
import 'arabic_date_time_formatter.dart';
import 'design_components.dart';

/// Shared post summary card matching Kotlin `core/ui/AcademicPostCard.kt`.
class AcademicPostCard extends StatelessWidget {
  const AcademicPostCard({
    super.key,
    required this.post,
    required this.departments,
    required this.majors,
    required this.showStatusChip,
    required this.onTap,
  });

  final AcademicPost post;
  final List<Department> departments;
  final List<Major> majors;
  final bool showStatusChip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deptName = departments
            .where((d) => d.id == post.departmentId)
            .map((d) => d.nameAr)
            .firstOrNull ??
        'القسم';
    final majorName = majors
        .where((m) => m.id == post.majorId)
        .map((m) => m.nameAr)
        .firstOrNull;
    final audienceParts = <String>[
      deptName,
      if (majorName != null && majorName.trim().isNotEmpty) majorName,
      if (post.academicYear != AcademicYear.all) post.academicYear.arabicLabel,
    ];
    final audienceText = audienceParts.join(' • ');
    final accent = post.category.accentColor(theme.colorScheme);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: theme.colorScheme.outline.withValues(alpha: 0.4),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (post.category == PostCategory.announcement)
                            AnnouncementTypeBadge(type: post.announcementType)
                          else
                            CategoryBadge(category: post.category),
                          if (post.pinned) ...[
                            const SizedBox(width: 6),
                            const PinnedAnnouncementBadge(),
                          ],
                          const Spacer(),
                          if (showStatusChip)
                            PostStatusChip(status: post.status)
                          else
                            Text(
                              ArabicDateTimeFormatter.formatDateTime(
                                post.publishedAtMillis ?? post.updatedAtMillis,
                              ),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        post.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        post.content,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (post.category == PostCategory.task &&
                          post.dueAtMillis != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.tertiaryContainer
                                .withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 16,
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'موعد التسليم: ${ArabicDateTimeFormatter.formatDate(post.dueAtMillis!)} (${ArabicDateTimeFormatter.formatRelativeDue(post.dueAtMillis!)})',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color:
                                        theme.colorScheme.onTertiaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              audienceText,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (post.attachments.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: theme
                                    .colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.attach_file_rounded,
                                    size: 14,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${post.attachments.length} مرفق',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
