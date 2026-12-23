import 'package:flutter/material.dart';

import '../model/academic_enums.dart';
import 'theme/app_colors.dart';

extension PostCategoryUiX on PostCategory {
  IconData get icon => switch (this) {
        PostCategory.announcement => Icons.campaign_rounded,
        PostCategory.schedule => Icons.calendar_month_rounded,
        PostCategory.regulation => Icons.gavel_rounded,
        PostCategory.document => Icons.description_rounded,
        PostCategory.task => Icons.assignment_rounded,
      };

  Color accentColor(ColorScheme scheme) => switch (this) {
        PostCategory.announcement => scheme.primary,
        PostCategory.schedule => scheme.secondary,
        PostCategory.regulation => AppColors.statusNeutralFg,
        PostCategory.document => AppColors.statusApprovedFg,
        PostCategory.task => scheme.tertiary,
      };
}

extension AnnouncementTypeUiX on AnnouncementType {
  IconData get icon => switch (this) {
        AnnouncementType.generalNews => Icons.newspaper_rounded,
        AnnouncementType.academicUpdate => Icons.sync_rounded,
        AnnouncementType.urgent => Icons.priority_high_rounded,
        AnnouncementType.examNotice => Icons.quiz_rounded,
        AnnouncementType.event => Icons.event_rounded,
      };
}

class CategoryBadge extends StatelessWidget {
  const CategoryBadge({super.key, required this.category});

  final PostCategory category;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (category) {
      PostCategory.announcement => (
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
        ),
      PostCategory.schedule => (
          scheme.secondaryContainer,
          scheme.onSecondaryContainer,
        ),
      PostCategory.regulation => (
          AppColors.statusNeutralBg,
          AppColors.statusNeutralFg,
        ),
      PostCategory.document => (
          AppColors.statusApprovedBg,
          AppColors.statusApprovedFg,
        ),
      PostCategory.task => (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(category.icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Text(
            category.arabicLabel,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class AnnouncementTypeBadge extends StatelessWidget {
  const AnnouncementTypeBadge({super.key, required this.type});

  final AnnouncementType type;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg) = switch (type) {
      AnnouncementType.generalNews => (
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
        ),
      AnnouncementType.academicUpdate => (
          AppColors.statusApprovedBg,
          AppColors.statusApprovedFg,
        ),
      AnnouncementType.urgent => (
          AppColors.statusRejectedBg,
          AppColors.statusRejectedFg,
        ),
      AnnouncementType.examNotice => (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
        ),
      AnnouncementType.event => (
          scheme.secondaryContainer,
          scheme.onSecondaryContainer,
        ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(type.icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            type.arabicLabel,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class PinnedAnnouncementBadge extends StatelessWidget {
  const PinnedAnnouncementBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.secondary.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.push_pin_rounded,
            size: 13,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 4),
          Text(
            'مثبت',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
  });

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(50),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class VerificationStatusChip extends StatelessWidget {
  const VerificationStatusChip({super.key, required this.status});

  final VerificationStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      VerificationStatus.approved => (
          AppColors.statusApprovedBg,
          AppColors.statusApprovedFg,
        ),
      VerificationStatus.pending => (
          AppColors.statusPendingBg,
          AppColors.statusPendingFg,
        ),
      VerificationStatus.rejected || VerificationStatus.suspended => (
          AppColors.statusRejectedBg,
          AppColors.statusRejectedFg,
        ),
    };
    return StatusPill(label: status.arabicLabel, bg: bg, fg: fg);
  }
}

class PostStatusChip extends StatelessWidget {
  const PostStatusChip({super.key, required this.status});

  final PostStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      PostStatus.published => (
          AppColors.statusApprovedBg,
          AppColors.statusApprovedFg,
        ),
      PostStatus.draft => (
          AppColors.statusPendingBg,
          AppColors.statusPendingFg,
        ),
      PostStatus.archived => (
          AppColors.statusNeutralBg,
          AppColors.statusNeutralFg,
        ),
      PostStatus.withdrawn => (
          AppColors.statusRejectedBg,
          AppColors.statusRejectedFg,
        ),
    };
    return StatusPill(label: status.arabicLabel, bg: bg, fg: fg);
  }
}

class InteractiveQuickStatPill extends StatelessWidget {
  const InteractiveQuickStatPill({
    super.key,
    required this.icon,
    required this.label,
    required this.countText,
    required this.containerColor,
    required this.contentColor,
    required this.onClick,
  });

  final IconData icon;
  final String label;
  final String countText;
  final Color containerColor;
  final Color contentColor;
  final VoidCallback onClick;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: containerColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: contentColor.withValues(alpha: 0.14)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onClick,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: contentColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 18, color: contentColor),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    countText,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: contentColor,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: contentColor.withValues(alpha: 0.85),
                        ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyAcademicState extends StatelessWidget {
  const EmptyAcademicState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 34, color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}

class AcademicPillSearchBar extends StatelessWidget {
  const AcademicPillSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.placeholderText,
    this.resultCountLabel,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String placeholderText;
  final String? resultCountLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      elevation: 1,
      shadowColor: Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: theme.colorScheme.outline.withValues(alpha: 0.55),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            return TextField(
              controller: controller,
              onChanged: onChanged,
              maxLines: 1,
              decoration: InputDecoration(
                hintText: placeholderText,
                hintStyle: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: theme.colorScheme.primary,
                ),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (resultCountLabel != null &&
                        resultCountLabel!.trim().isNotEmpty)
                      Container(
                        margin: const EdgeInsetsDirectional.only(end: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(50),
                        ),
                        child: Text(
                          resultCountLabel!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (value.text.isNotEmpty)
                      IconButton(
                        tooltip: 'مسح البحث',
                        icon: Icon(
                          Icons.clear_rounded,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                        },
                      ),
                  ],
                ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            );
          },
        ),
      ),
    );
  }
}

class UploadProgressCard extends StatelessWidget {
  const UploadProgressCard({
    super.key,
    required this.progress,
    required this.statusLabel,
    required this.completedFiles,
    required this.totalFiles,
  });

  final double progress;
  final String statusLabel;
  final int completedFiles;
  final int totalFiles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    final percent = (clamped * 100).toInt();
    final countPrefix = totalFiles > 1 ? '$completedFiles/$totalFiles • ' : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Icons.cloud_upload_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusLabel.trim().isEmpty
                      ? 'جارٍ رفع الملف إلى التخزين السحابي...'
                      : statusLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$countPrefix$percent%',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: clamped, minHeight: 6),
          ),
        ],
      ),
    );
  }
}
