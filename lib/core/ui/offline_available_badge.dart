import 'package:flutter/material.dart';

/// Badge indicating a regulation/attachment is cached locally for offline use.
/// Ported from Kotlin `core/ui/OfflineAvailableBadge.kt`.
class OfflineAvailableBadge extends StatelessWidget {
  const OfflineAvailableBadge({super.key});

  static const String label = 'متاح دون إنترنت';
  static const String semanticDescription =
      'هذا الملف محفوظ محليًا ومتاح دون إنترنت';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: semanticDescription,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.offline_pin_rounded,
              size: 14,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSecondaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
