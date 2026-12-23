import 'package:flutter/material.dart';

/// Main navigation tabs matching Kotlin `core/ui/PortalTab.kt`.
enum PortalTab {
  feed('الإعلانات', Icons.campaign_rounded, Icons.campaign_outlined),
  schedule(
    'الجدول',
    Icons.calendar_month_rounded,
    Icons.calendar_month_outlined,
  ),
  tasks('المهام', Icons.assignment_rounded, Icons.assignment_outlined),
  regulations('اللوائح', Icons.gavel_rounded, Icons.gavel_outlined),
  notifications(
    'التنبيهات',
    Icons.notifications_rounded,
    Icons.notifications_outlined,
  ),
  admin(
    'الإدارة',
    Icons.admin_panel_settings_rounded,
    Icons.admin_panel_settings_outlined,
  ),
  profile('حسابي', Icons.person_rounded, Icons.person_outlined);

  const PortalTab(this.label, this.selectedIcon, this.unselectedIcon);

  final String label;
  final IconData selectedIcon;
  final IconData unselectedIcon;
}
