import 'package:flutter/material.dart';

import '../../../core/model/notification_and_audit_models.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/ui/arabic_date_time_formatter.dart';
import '../../../core/ui/design_components.dart';

/// Notifications feed screen mirroring Kotlin `NotificationsScreen.kt`.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.notificationsState,
    required this.onNotificationTap,
    required this.onMarkAllRead,
  });

  final UiState<List<TargetedNotification>> notificationsState;
  final ValueChanged<TargetedNotification> onNotificationTap;
  final ValueChanged<List<TargetedNotification>> onMarkAllRead;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: switch (widget.notificationsState) {
          UiLoading<List<TargetedNotification>>() => const Center(
              child: CircularProgressIndicator(),
            ),
          UiError<List<TargetedNotification>>(:final message) => Center(
              child: EmptyAcademicState(
                icon: Icons.notifications_none_rounded,
                title: 'تعذر تحميل التنبيهات',
                subtitle: message,
              ),
            ),
          UiSuccess<List<TargetedNotification>>(:final data) => () {
              final unreadCount = data.where((n) => !n.isRead).length;
              final displayed = _unreadOnly
                  ? data.where((n) => !n.isRead).toList()
                  : data;

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: (data.isNotEmpty ? 1 : 0) +
                    (displayed.isEmpty ? 1 : displayed.length),
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  if (data.isNotEmpty && index == 0) {
                    return Row(
                      children: [
                        FilterChip(
                          selected: !_unreadOnly,
                          label: Text('الكل (${data.length})'),
                          onSelected: (_) =>
                              setState(() => _unreadOnly = false),
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          selected: _unreadOnly,
                          label: Text('غير المقروءة ($unreadCount)'),
                          onSelected: (_) => setState(() => _unreadOnly = true),
                        ),
                        const Spacer(),
                        if (unreadCount > 0)
                          TextButton.icon(
                            key: const Key('mark_all_notifications_read'),
                            onPressed: () => widget.onMarkAllRead(data),
                            icon: const Icon(Icons.done_all_rounded, size: 18),
                            label: const Text('قراءة الكل'),
                          ),
                      ],
                    );
                  }

                  if (displayed.isEmpty) {
                    return EmptyAcademicState(
                      icon: Icons.notifications_none_rounded,
                      title: _unreadOnly
                          ? 'لا توجد تنبيهات غير مقروءة'
                          : 'لا توجد تنبيهات حاليًا',
                      subtitle:
                          'عندما ينشر رئيس القسم إعلانًا أو مهمة مع تفعيل التنبيه سيظهر هنا فورًا.',
                    );
                  }

                  final item = displayed[data.isNotEmpty ? index - 1 : index];
                  return Card(
                    key: Key('notification_card_${item.id}'),
                    color: item.isRead
                        ? scheme.surface
                        : scheme.primaryContainer.withValues(alpha: 0.35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: item.isRead
                            ? scheme.outline.withValues(alpha: 0.4)
                            : scheme.primary.withValues(alpha: 0.35),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => widget.onNotificationTap(item),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (!item.isRead) ...[
                                  Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: scheme.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                CategoryBadge(category: item.category),
                                const Spacer(),
                                Text(
                                  ArabicDateTimeFormatter.formatDateTime(
                                    item.createdAtMillis,
                                  ),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: item.isRead
                                    ? FontWeight.w500
                                    : FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.body,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            }(),
        },
      ),
    );
  }
}
