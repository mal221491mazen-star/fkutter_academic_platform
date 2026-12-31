import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../controller/schedule_controller.dart';
import '../model/course_schedule_entry.dart';
import '../model/schedule_exception.dart';
import '../model/schedule_import_analyzer.dart';
import '../model/schedule_model.dart';

enum _ScheduleViewMode {
  cards('بطاقات', Icons.view_agenda_rounded),
  table('جدول منظم', Icons.table_rows_rounded),
  matrix('شبكة الأسبوع', Icons.grid_view_rounded);

  const _ScheduleViewMode(this.arabicLabel, this.icon);
  final String arabicLabel;
  final IconData icon;
}

/// Weekly schedule view matching Kotlin `ScheduleScreen.kt`:
/// Cards / Table / Matrix view modes, Sat–Thu tabs, session color chips,
/// schedule exceptions, ICS/PDF export, and conflict-checked Excel/CSV import preview.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    super.key,
    required this.profile,
    required this.controller,
    required this.departments,
    required this.majors,
    required this.studyGroups,
    required this.onFeedback,
  });

  final UserProfile profile;
  final ScheduleController controller;
  final List<Department> departments;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final void Function(String message) onFeedback;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  _ScheduleViewMode _viewMode = _ScheduleViewMode.cards;

  UserProfile get profile => widget.profile;
  ScheduleController get controller => widget.controller;
  List<Department> get departments => widget.departments;
  List<Major> get majors => widget.majors;
  List<StudyGroup> get studyGroups => widget.studyGroups;
  void Function(String message) get onFeedback => widget.onFeedback;

  String _activeDeptId() => controller.resolveActiveManagementDeptId(departments);

  bool _canManageSchedule() {
    final dept = _activeDeptId();
    return dept.isNotEmpty && profile.canManageDepartmentContentIn(dept);
  }

  bool _canCreateException() {
    final dept = _activeDeptId();
    return dept.isNotEmpty && profile.canCreateAnyCourseContent(dept);
  }

  @override
  Widget build(BuildContext context) {
    final canManage = _canManageSchedule();
    final canCreateExc = _canCreateException();
    final schedulesState = controller.schedulesState;
    final exceptionsState = controller.exceptionsState;
    final selectedDay = controller.selectedDay;
    final importState = controller.importState;

    final allEntries = schedulesState is UiSuccess<List<CourseScheduleEntry>>
        ? schedulesState.data
        : const <CourseScheduleEntry>[];
    final todayDay = WeekdayArabic.todayOrSaturday();
    final todayCount =
        allEntries.where((e) => e.dayOfWeek == todayDay).length;
    final excCount = exceptionsState is UiSuccess<List<ScheduleException>>
        ? exceptionsState.data
            .where((e) => e.status == ScheduleChangeStatus.published)
            .length
        : 0;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                colors: [
                  scheme.primary,
                  scheme.primary.withValues(alpha: 0.84),
                ],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'جدول المحاضرات الأسبوعي',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'إجمالي الحصص: ${allEntries.length} • استثناءات نشطة: $excCount',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        todayDay.arabicLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '$todayCount حصة',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _ScheduleToolbar(
          canManageSchedule: canManage,
          canCreateException: canCreateExc,
          isBusy: controller.isBusy || importState.isParsing,
          onExportIcs: () => controller.exportScheduleIcs('جدول المحاضرات'),
          onExportPdf: () => controller.exportSchedulePdf('الجدول الدراسي الأسبوعي'),
          onImportFile: () => controller.pickAndLoadImportFile(
            targetDepartmentId: _activeDeptId(),
            departments: departments,
            majors: majors,
            studyGroups: studyGroups,
          ),
          onAddEntry: () => _showEntryEditor(context),
          onAddException: () => _showExceptionEditor(context),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Row(
            children: _ScheduleViewMode.values
                .map(
                  (mode) => Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      avatar: Icon(mode.icon, size: 16),
                      selected: _viewMode == mode,
                      label: Text(mode.arabicLabel),
                      onSelected: (_) => setState(() => _viewMode = mode),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        if (importState.parseError != null && importState.analysis == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _InlineBanner(
              icon: Icons.error_outline_rounded,
              bg: AppColors.statusRejectedBg,
              fg: AppColors.statusRejectedFg,
              text: importState.parseError!,
              onDismiss: controller.clearImportPreview,
            ),
          ),
        if (importState.analysis != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _ImportPreviewCard(
              analysis: importState.analysis!,
              estimatedAudienceCount: importState.estimatedAudienceCount,
              isCommitting: importState.isCommitting,
              onCancel: controller.clearImportPreview,
              onOpenDetails: () => _showImportPreviewSheet(context, importState),
            ),
          ),
        if (_viewMode == _ScheduleViewMode.cards)
          _DaySelectorBar(
            selectedDay: selectedDay,
            schedulesState: schedulesState,
            onDaySelected: controller.selectDay,
          ),
        Expanded(
          child: switch (_viewMode) {
            _ScheduleViewMode.cards => _ScheduleBody(
                profile: profile,
                selectedDay: selectedDay,
                schedulesState: schedulesState,
                exceptionsState: exceptionsState,
                canManage: canManage,
                onEditEntry: (entry) =>
                    _showEntryEditor(context, existing: entry),
                onDeleteEntry: (entry) => _confirmArchiveEntry(context, entry),
                onSeedSample: () => controller.seedSampleSchedule(departments),
                onUpdateExceptionStatus: (exc, status) =>
                    controller.updateScheduleExceptionStatus(
                  exc,
                  status,
                  notifyAudience: status == ScheduleChangeStatus.published ||
                      status == ScheduleChangeStatus.cancelled,
                ),
                onFeedback: onFeedback,
              ),
            _ScheduleViewMode.table => _ScheduleTableView(
                schedulesState: schedulesState,
                canManage: canManage,
                onEditEntry: (entry) =>
                    _showEntryEditor(context, existing: entry),
              ),
            _ScheduleViewMode.matrix => _ScheduleMatrixView(
                schedulesState: schedulesState,
                onTapEntry: canManage
                    ? (entry) => _showEntryEditor(context, existing: entry)
                    : null,
              ),
          },
        ),
      ],
    );
  }

  Future<void> _confirmArchiveEntry(
    BuildContext context,
    CourseScheduleEntry entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('أرشفة الحصة الدراسية'),
        content: Text('هل تريد أرشفة «${entry.courseName}» (${entry.courseCode})؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('أرشفة'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.deleteScheduleEntry(entry);
    }
  }

  Future<void> _showEntryEditor(
    BuildContext context, {
    CourseScheduleEntry? existing,
  }) async {
    final deptId = existing?.departmentId ?? _activeDeptId();
    if (deptId.isEmpty) {
      onFeedback('يرجى تحديد القسم الأكاديمي أولًا.');
      return;
    }
    Department? dept;
    for (final d in departments) {
      if (d.id == deptId) {
        dept = d;
        break;
      }
    }
    final collegeId = existing?.collegeId ?? (dept?.collegeId ?? 'col_eng');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _ScheduleEntrySheet(
        existing: existing,
        collegeId: collegeId,
        departmentId: deptId,
        initialDay: existing?.dayOfWeek ?? controller.selectedDay,
        majors: majors.where((m) => m.departmentId == deptId).toList(),
        studyGroups:
            studyGroups.where((g) => g.departmentId == deptId).toList(),
        onSave: ({
          required majorId,
          required groupId,
          required academicYear,
          required dayOfWeek,
          required startTime,
          required endTime,
          required courseCode,
          required courseName,
          required instructorName,
          required room,
          required sessionType,
          required notes,
        }) async {
          final ok = await controller.saveScheduleEntry(
            existingId: existing?.id,
            collegeId: collegeId,
            departmentId: deptId,
            majorId: majorId,
            groupId: groupId,
            academicYear: academicYear,
            dayOfWeek: dayOfWeek,
            startTime: startTime,
            endTime: endTime,
            courseCode: courseCode,
            courseName: courseName,
            instructorName: instructorName,
            room: room,
            sessionType: sessionType,
            notes: notes,
          );
          if (ok && ctx.mounted) Navigator.pop(ctx);
        },
      ),
    );
  }

  Future<void> _showExceptionEditor(BuildContext context) async {
    final deptId = _activeDeptId();
    if (deptId.isEmpty) {
      onFeedback('يرجى تحديد القسم الأكاديمي أولًا.');
      return;
    }
    Department? dept;
    for (final d in departments) {
      if (d.id == deptId) {
        dept = d;
        break;
      }
    }
    final collegeId = dept?.collegeId ?? 'col_eng';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _ScheduleExceptionSheet(
        collegeId: collegeId,
        departmentId: deptId,
        initialDay: controller.selectedDay,
        requireReason: dept?.requireScheduleChangeReason ?? false,
        majors: majors.where((m) => m.departmentId == deptId).toList(),
        studyGroups:
            studyGroups.where((g) => g.departmentId == deptId).toList(),
        onSave: ({
          required majorId,
          required groupId,
          required academicYear,
          required courseCode,
          required courseName,
          required instructorName,
          required changeType,
          required status,
          required deliveryMode,
          required onlineMeetingUrl,
          required makeupRelation,
          required eventDateMillis,
          required eventDateLabel,
          required dayOfWeek,
          required newStartTime,
          required newEndTime,
          required newRoom,
          required sessionType,
          required reason,
          required notifyAudience,
        }) async {
          final ok = await controller.saveScheduleException(
            collegeId: collegeId,
            departmentId: deptId,
            majorId: majorId,
            groupId: groupId,
            academicYear: academicYear,
            courseCode: courseCode,
            courseName: courseName,
            instructorName: instructorName,
            changeType: changeType,
            status: status,
            deliveryMode: deliveryMode,
            onlineMeetingUrl: onlineMeetingUrl,
            makeupRelation: makeupRelation,
            eventDateMillis: eventDateMillis,
            eventDateLabel: eventDateLabel,
            dayOfWeek: dayOfWeek,
            newStartTime: newStartTime,
            newEndTime: newEndTime,
            newRoom: newRoom,
            sessionType: sessionType,
            reason: reason,
            departments: departments,
            notifyAudience: notifyAudience,
          );
          if (ok && ctx.mounted) Navigator.pop(ctx);
        },
      ),
    );
  }

  Future<void> _showImportPreviewSheet(
    BuildContext context,
    ScheduleImportUiState importState,
  ) async {
    final analysis = importState.analysis;
    if (analysis == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _ImportPreviewSheet(
        analysis: analysis,
        estimatedAudienceCount: importState.estimatedAudienceCount,
        onCommit: ({
          required sendNotification,
          required title,
          required body,
        }) async {
          final ok = await controller.commitScheduleImport(
            targetDepartmentId: _activeDeptId(),
            departments: departments,
            sendNotification: sendNotification,
            notificationTitle: title,
            notificationBody: body,
          );
          if (ok && ctx.mounted) Navigator.pop(ctx);
        },
      ),
    );
  }
}

class _ScheduleToolbar extends StatelessWidget {
  const _ScheduleToolbar({
    required this.canManageSchedule,
    required this.canCreateException,
    required this.isBusy,
    required this.onExportIcs,
    required this.onExportPdf,
    required this.onImportFile,
    required this.onAddEntry,
    required this.onAddException,
  });

  final bool canManageSchedule;
  final bool canCreateException;
  final bool isBusy;
  final VoidCallback onExportIcs;
  final VoidCallback onExportPdf;
  final VoidCallback onImportFile;
  final VoidCallback onAddEntry;
  final VoidCallback onAddException;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          ActionChip(
            avatar: const Icon(Icons.event_rounded, size: 18),
            label: const Text('تصدير ICS'),
            onPressed: isBusy ? null : onExportIcs,
          ),
          const SizedBox(width: 8),
          ActionChip(
            avatar: const Icon(Icons.picture_as_pdf_rounded, size: 18),
            label: const Text('تصدير PDF'),
            onPressed: isBusy ? null : onExportPdf,
          ),
          if (canCreateException) ...[
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.swap_horiz_rounded, size: 18),
              label: const Text('محاضرة تعويضية'),
              onPressed: isBusy ? null : onAddException,
            ),
          ],
          if (canManageSchedule) ...[
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('استيراد Excel/CSV'),
              onPressed: isBusy ? null : onImportFile,
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.add_rounded, size: 18),
              label: const Text('إضافة حصة'),
              onPressed: isBusy ? null : onAddEntry,
            ),
          ],
        ],
      ),
    );
  }
}

class _DaySelectorBar extends StatelessWidget {
  const _DaySelectorBar({
    required this.selectedDay,
    required this.schedulesState,
    required this.onDaySelected,
  });

  final WeekdayArabic selectedDay;
  final UiState<List<CourseScheduleEntry>> schedulesState;
  final ValueChanged<WeekdayArabic> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final all = schedulesState is UiSuccess<List<CourseScheduleEntry>>
        ? (schedulesState as UiSuccess<List<CourseScheduleEntry>>).data
        : const <CourseScheduleEntry>[];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: WeekdayArabic.values.map((day) {
          final count = all.where((e) => e.dayOfWeek == day).length;
          final isSelected = day == selectedDay;
          return Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              key: Key('day_chip_${day.wireName}'),
              selected: isSelected,
              label: Text(count > 0 ? '${day.arabicLabel} ($count)' : day.arabicLabel),
              onSelected: (_) => onDaySelected(day),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ScheduleBody extends StatelessWidget {
  const _ScheduleBody({
    required this.profile,
    required this.selectedDay,
    required this.schedulesState,
    required this.exceptionsState,
    required this.canManage,
    required this.onEditEntry,
    required this.onDeleteEntry,
    required this.onSeedSample,
    required this.onUpdateExceptionStatus,
    required this.onFeedback,
  });

  final UserProfile profile;
  final WeekdayArabic selectedDay;
  final UiState<List<CourseScheduleEntry>> schedulesState;
  final UiState<List<ScheduleException>> exceptionsState;
  final bool canManage;
  final ValueChanged<CourseScheduleEntry> onEditEntry;
  final ValueChanged<CourseScheduleEntry> onDeleteEntry;
  final VoidCallback onSeedSample;
  final void Function(ScheduleException exc, ScheduleChangeStatus status)
      onUpdateExceptionStatus;
  final void Function(String message) onFeedback;

  @override
  Widget build(BuildContext context) {
    if (schedulesState is UiLoading<List<CourseScheduleEntry>>) {
      return const Center(child: CircularProgressIndicator());
    }
    if (schedulesState is UiError<List<CourseScheduleEntry>>) {
      final err = (schedulesState as UiError<List<CourseScheduleEntry>>).message;
      return Center(
        child: EmptyAcademicState(
          icon: Icons.error_outline_rounded,
          title: 'تعذر تحميل الجدول',
          subtitle: err,
        ),
      );
    }

    final allEntries =
        (schedulesState as UiSuccess<List<CourseScheduleEntry>>).data;
    final dayEntries = allEntries
        .where((e) => e.dayOfWeek == selectedDay)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));

    final allExceptions = exceptionsState is UiSuccess<List<ScheduleException>>
        ? (exceptionsState as UiSuccess<List<ScheduleException>>).data
        : const <ScheduleException>[];
    final relevantExceptions = allExceptions
        .where(
          (ex) =>
              ex.dayOfWeek == selectedDay ||
              ex.status == ScheduleChangeStatus.published,
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (dayEntries.isEmpty)
          EmptyAcademicState(
            icon: Icons.calendar_today_rounded,
            title: 'لا توجد حصص يوم ${selectedDay.arabicLabel}',
            subtitle: allEntries.isEmpty
                ? 'لم يتم نشر الجدول الدراسي بعد.'
                : 'اختر يومًا آخر للاطلاع على المحاضرات والمعامل.',
            action: canManage && allEntries.isEmpty
                ? OutlinedButton.icon(
                    onPressed: onSeedSample,
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: const Text('تهيئة جدول نموذجي'),
                  )
                : null,
          )
        else
          ...dayEntries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SessionCard(
                entry: entry,
                canManage: canManage,
                onEdit: () => onEditEntry(entry),
                onArchive: () => onDeleteEntry(entry),
              ),
            ),
          ),
        if (relevantExceptions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'المحاضرات التعويضية والتغييرات المؤقتة (${relevantExceptions.length})',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...relevantExceptions.map(
            (exc) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ExceptionCard(
                exception: exc,
                canManage: profile.canManageCourse(
                  exc.departmentId,
                  exc.courseCode,
                ),
                onUpdateStatus: (status) => onUpdateExceptionStatus(exc, status),
                onFeedback: onFeedback,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.entry,
    required this.canManage,
    required this.onEdit,
    required this.onArchive,
  });

  final CourseScheduleEntry entry;
  final bool canManage;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (entry.sessionType) {
      SessionType.lecture => (AppColors.lectureBg, AppColors.lectureFg),
      SessionType.lab => (AppColors.labBg, AppColors.labFg),
      SessionType.tutorial => (AppColors.tutorialBg, AppColors.tutorialFg),
    };
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusPill(label: entry.sessionType.arabicLabel, bg: bg, fg: fg),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.statusNeutralBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    entry.courseCode,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.statusNeutralFg,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  '${entry.startTime} - ${entry.endTime}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              entry.courseName,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                if (entry.room.trim().isNotEmpty)
                  _MetaChip(icon: Icons.room_outlined, text: entry.room),
                if (entry.instructorName.trim().isNotEmpty)
                  _MetaChip(
                    icon: Icons.person_outline_rounded,
                    text: entry.instructorName,
                  ),
                _MetaChip(
                  icon: Icons.school_outlined,
                  text: entry.academicYear.arabicLabel,
                ),
              ],
            ),
            if (entry.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                entry.notes,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (canManage) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('تعديل'),
                  ),
                  TextButton.icon(
                    onPressed: onArchive,
                    icon: const Icon(Icons.archive_outlined, size: 18),
                    label: const Text('أرشفة'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExceptionCard extends StatelessWidget {
  const _ExceptionCard({
    required this.exception,
    required this.canManage,
    required this.onUpdateStatus,
    required this.onFeedback,
  });

  final ScheduleException exception;
  final bool canManage;
  final ValueChanged<ScheduleChangeStatus> onUpdateStatus;
  final void Function(String message) onFeedback;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (exception.changeType) {
      ScheduleChangeType.cancellation => (
          AppColors.statusRejectedBg,
          AppColors.statusRejectedFg,
        ),
      ScheduleChangeType.makeupLecture => (
          AppColors.statusApprovedBg,
          AppColors.statusApprovedFg,
        ),
      ScheduleChangeType.timeChange || ScheduleChangeType.roomChange => (
          AppColors.statusPendingBg,
          AppColors.statusPendingFg,
        ),
    };
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: fg.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusPill(
                  label: exception.changeType.arabicLabel,
                  bg: bg,
                  fg: fg,
                ),
                const SizedBox(width: 8),
                StatusPill(
                  label: exception.status.arabicLabel,
                  bg: AppColors.statusNeutralBg,
                  fg: AppColors.statusNeutralFg,
                ),
                const Spacer(),
                Text(
                  exception.eventDateLabel,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${exception.courseName} (${exception.courseCode})',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                _MetaChip(
                  icon: Icons.calendar_today_outlined,
                  text: exception.dayOfWeek.arabicLabel,
                ),
                if (exception.newStartTime.isNotEmpty &&
                    exception.newEndTime.isNotEmpty)
                  _MetaChip(
                    icon: Icons.access_time_rounded,
                    text: '${exception.newStartTime} - ${exception.newEndTime}',
                  ),
                if (exception.deliveryMode == ScheduleDeliveryMode.online)
                  const _MetaChip(
                    icon: Icons.videocam_outlined,
                    text: 'عن بُعد',
                  )
                else if (exception.newRoom.isNotEmpty)
                  _MetaChip(icon: Icons.room_outlined, text: exception.newRoom),
              ],
            ),
            if (exception.reason.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                exception.reason,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (exception.deliveryMode == ScheduleDeliveryMode.online &&
                exception.onlineMeetingUrl.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final uri = Uri.tryParse(exception.onlineMeetingUrl.trim());
                  if (uri == null ||
                      !await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      )) {
                    onFeedback('تعذر فتح رابط المحاضرة.');
                  }
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('فتح رابط المحاضرة'),
              ),
            ],
            if (canManage) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (exception.status == ScheduleChangeStatus.draft)
                    FilledButton.tonal(
                      onPressed: () =>
                          onUpdateStatus(ScheduleChangeStatus.published),
                      child: const Text('نشر وإشعار'),
                    ),
                  if (exception.status == ScheduleChangeStatus.published)
                    OutlinedButton(
                      onPressed: () =>
                          onUpdateStatus(ScheduleChangeStatus.completed),
                      child: const Text('تحديد كمنتهية'),
                    ),
                  if (exception.status != ScheduleChangeStatus.cancelled)
                    TextButton(
                      onPressed: () =>
                          onUpdateStatus(ScheduleChangeStatus.cancelled),
                      child: const Text('إلغاء'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: muted),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }
}

class _InlineBanner extends StatelessWidget {
  const _InlineBanner({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.text,
    required this.onDismiss,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final String text;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close_rounded, color: fg, size: 18),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}

class _ImportPreviewCard extends StatelessWidget {
  const _ImportPreviewCard({
    required this.analysis,
    required this.estimatedAudienceCount,
    required this.isCommitting,
    required this.onCancel,
    required this.onOpenDetails,
  });

  final ScheduleImportAnalysis analysis;
  final int estimatedAudienceCount;
  final bool isCommitting;
  final VoidCallback onCancel;
  final VoidCallback onOpenDetails;

  @override
  Widget build(BuildContext context) {
    final hasMissing = analysis.missingRequiredColumns.isNotEmpty;
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'معاينة استيراد: ${analysis.fileName} (${analysis.formatLabel})',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            if (hasMissing)
              Text(
                'أعمدة مفقودة: ${analysis.missingRequiredColumns.join("، ")}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.statusRejectedFg,
                ),
              )
            else
              Text(
                'جديد: ${analysis.newCount} • تحديث: ${analysis.updateCount} • تعارض: ${analysis.conflictCount} • أخطاء: ${analysis.errorCount} • جمهور متوقع: $estimatedAudienceCount',
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: isCommitting ? null : onCancel,
                  child: const Text('إلغاء'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: isCommitting || hasMissing ? null : onOpenDetails,
                  child: const Text('مراجعة واعتماد'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportPreviewSheet extends StatefulWidget {
  const _ImportPreviewSheet({
    required this.analysis,
    required this.estimatedAudienceCount,
    required this.onCommit,
  });

  final ScheduleImportAnalysis analysis;
  final int estimatedAudienceCount;
  final Future<void> Function({
    required bool sendNotification,
    required String title,
    required String body,
  }) onCommit;

  @override
  State<_ImportPreviewSheet> createState() => _ImportPreviewSheetState();
}

class _ImportPreviewSheetState extends State<_ImportPreviewSheet> {
  bool _sendNotification = true;
  bool _submitting = false;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: 'تحديث جدول المحاضرات');
    _bodyCtrl = TextEditingController(
      text:
          'تم نشر ${widget.analysis.publishableEntries.length} حصة جديدة/محدثة في الجدول الدراسي.',
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final analysis = widget.analysis;
    final canCommit = analysis.publishableEntries.isNotEmpty && !_submitting;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تفاصيل استيراد ${analysis.fileName}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'إجمالي الصفوف: ${analysis.totalRows} • قابل للنشر: ${analysis.publishableEntries.length} • تعارضات: ${analysis.conflictCount} • مكرر: ${analysis.duplicateCount} • أخطاء: ${analysis.errorCount}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: analysis.rows.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, idx) {
                    final row = analysis.rows[idx];
                    final (bg, fg) = switch (row.status) {
                      ScheduleImportRowStatus.newEntry => (
                          AppColors.statusApprovedBg,
                          AppColors.statusApprovedFg,
                        ),
                      ScheduleImportRowStatus.updateProposed => (
                          AppColors.statusPendingBg,
                          AppColors.statusPendingFg,
                        ),
                      ScheduleImportRowStatus.unchanged => (
                          AppColors.statusNeutralBg,
                          AppColors.statusNeutralFg,
                        ),
                      ScheduleImportRowStatus.conflict ||
                      ScheduleImportRowStatus.duplicateInFile ||
                      ScheduleImportRowStatus.error => (
                          AppColors.statusRejectedBg,
                          AppColors.statusRejectedFg,
                        ),
                    };
                    final detail = [
                      if (row.diffSummary.isNotEmpty) row.diffSummary,
                      ...row.errors,
                      ...row.conflicts.map((c) => '${c.typeLabel}: ${c.message}'),
                    ].join(' • ');

                    return ListTile(
                      dense: true,
                      title: Text(
                        'صف ${row.rowNumber}: ${row.rawCourseCode} - ${row.rawCourseName}',
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: detail.isEmpty ? null : Text(detail),
                      trailing: StatusPill(
                        label: row.status.arabicLabel,
                        bg: bg,
                        fg: fg,
                      ),
                    );
                  },
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _sendNotification,
                onChanged: (v) => setState(() => _sendNotification = v),
                title: const Text('إرسال إشعار وإعلان بتحديث الجدول'),
                subtitle: Text(
                  'الجمهور المتوقع: ${widget.estimatedAudienceCount} طالب',
                ),
              ),
              if (_sendNotification) ...[
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(labelText: 'عنوان الإشعار'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bodyCtrl,
                  decoration: const InputDecoration(labelText: 'نص الإشعار'),
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: canCommit
                      ? () async {
                          setState(() => _submitting = true);
                          await widget.onCommit(
                            sendNotification: _sendNotification,
                            title: _titleCtrl.text,
                            body: _bodyCtrl.text,
                          );
                          if (mounted) setState(() => _submitting = false);
                        }
                      : null,
                  child: Text(
                    _submitting
                        ? 'جارٍ اعتماد الجدول...'
                        : 'اعتماد ونشر (${analysis.publishableEntries.length} حصة)',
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

class _ScheduleEntrySheet extends StatefulWidget {
  const _ScheduleEntrySheet({
    this.existing,
    required this.collegeId,
    required this.departmentId,
    required this.initialDay,
    required this.majors,
    required this.studyGroups,
    required this.onSave,
  });

  final CourseScheduleEntry? existing;
  final String collegeId;
  final String departmentId;
  final WeekdayArabic initialDay;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final Future<void> Function({
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required WeekdayArabic dayOfWeek,
    required String startTime,
    required String endTime,
    required String courseCode,
    required String courseName,
    required String instructorName,
    required String room,
    required SessionType sessionType,
    required String notes,
  }) onSave;

  @override
  State<_ScheduleEntrySheet> createState() => _ScheduleEntrySheetState();
}

class _ScheduleEntrySheetState extends State<_ScheduleEntrySheet> {
  late final TextEditingController _codeCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _instructorCtrl;
  late final TextEditingController _roomCtrl;
  late final TextEditingController _startCtrl;
  late final TextEditingController _endCtrl;
  late final TextEditingController _notesCtrl;
  late WeekdayArabic _day;
  late AcademicYear _year;
  late SessionType _sessionType;
  late String _majorId;
  late String _groupId;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _codeCtrl = TextEditingController(text: ex?.courseCode ?? '');
    _nameCtrl = TextEditingController(text: ex?.courseName ?? '');
    _instructorCtrl = TextEditingController(text: ex?.instructorName ?? '');
    _roomCtrl = TextEditingController(text: ex?.room ?? '');
    _startCtrl = TextEditingController(text: ex?.startTime ?? '08:30');
    _endCtrl = TextEditingController(text: ex?.endTime ?? '10:00');
    _notesCtrl = TextEditingController(text: ex?.notes ?? '');
    _day = widget.initialDay;
    _year = ex?.academicYear ?? AcademicYear.year1;
    _sessionType = ex?.sessionType ?? SessionType.lecture;
    _majorId = ex?.majorId ?? '';
    _groupId = ex?.groupId ?? '';
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _instructorCtrl.dispose();
    _roomCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null ? 'إضافة حصة دراسية' : 'تعديل حصة دراسية',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codeCtrl,
                      decoration: const InputDecoration(labelText: 'رمز المقرر'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'اسم المقرر'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<WeekdayArabic>(
                      initialValue: _day,
                      decoration: const InputDecoration(labelText: 'اليوم'),
                      items: WeekdayArabic.values
                          .map(
                            (d) => DropdownMenuItem(
                              value: d,
                              child: Text(d.arabicLabel),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _day = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<SessionType>(
                      initialValue: _sessionType,
                      decoration: const InputDecoration(labelText: 'نوع الجلسة'),
                      items: SessionType.values
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.arabicLabel),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _sessionType = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _startCtrl,
                      decoration:
                          const InputDecoration(labelText: 'البداية (HH:mm)'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _endCtrl,
                      decoration:
                          const InputDecoration(labelText: 'النهاية (HH:mm)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _roomCtrl,
                decoration:
                    const InputDecoration(labelText: 'القاعة أو المختبر'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _instructorCtrl,
                decoration: const InputDecoration(labelText: 'اسم المدرس'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<AcademicYear>(
                      initialValue: _year,
                      decoration:
                          const InputDecoration(labelText: 'السنة الدراسية'),
                      items: AcademicYear.values
                          .map(
                            (y) => DropdownMenuItem(
                              value: y,
                              child: Text(y.arabicLabel),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _year = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _majorId,
                      decoration: const InputDecoration(labelText: 'التخصص'),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('مقرر مشترك'),
                        ),
                        ...widget.majors.map(
                          (m) => DropdownMenuItem(
                            value: m.id,
                            child: Text(m.nameAr),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _majorId = v ?? ''),
                    ),
                  ),
                ],
              ),
              if (widget.studyGroups.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _groupId,
                  decoration: const InputDecoration(labelText: 'المجموعة'),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('جميع المجموعات'),
                    ),
                    ...widget.studyGroups.map(
                      (g) => DropdownMenuItem(
                        value: g.id,
                        child: Text(g.nameAr),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _groupId = v ?? ''),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: 'ملاحظات (اختياري)'),
                maxLines: 2,
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => widget.onSave(
                  majorId: _majorId,
                  groupId: _groupId,
                  academicYear: _year,
                  dayOfWeek: _day,
                  startTime: _startCtrl.text,
                  endTime: _endCtrl.text,
                  courseCode: _codeCtrl.text,
                  courseName: _nameCtrl.text,
                  instructorName: _instructorCtrl.text,
                  room: _roomCtrl.text,
                  sessionType: _sessionType,
                  notes: _notesCtrl.text,
                ),
                child: const Text('حفظ الحصة'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleExceptionSheet extends StatefulWidget {
  const _ScheduleExceptionSheet({
    required this.collegeId,
    required this.departmentId,
    required this.initialDay,
    required this.requireReason,
    required this.majors,
    required this.studyGroups,
    required this.onSave,
  });

  final String collegeId;
  final String departmentId;
  final WeekdayArabic initialDay;
  final bool requireReason;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final Future<void> Function({
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required String courseCode,
    required String courseName,
    required String instructorName,
    required ScheduleChangeType changeType,
    required ScheduleChangeStatus status,
    required ScheduleDeliveryMode deliveryMode,
    required String onlineMeetingUrl,
    required MakeupRelationType makeupRelation,
    required int eventDateMillis,
    required String eventDateLabel,
    required WeekdayArabic dayOfWeek,
    required String newStartTime,
    required String newEndTime,
    required String newRoom,
    required SessionType sessionType,
    required String reason,
    required bool notifyAudience,
  }) onSave;

  @override
  State<_ScheduleExceptionSheet> createState() =>
      _ScheduleExceptionSheetState();
}

class _ScheduleExceptionSheetState extends State<_ScheduleExceptionSheet> {
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _instructorCtrl = TextEditingController();
  final _startCtrl = TextEditingController(text: '10:00');
  final _endCtrl = TextEditingController(text: '11:30');
  final _roomCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();

  ScheduleChangeType _changeType = ScheduleChangeType.makeupLecture;
  ScheduleDeliveryMode _deliveryMode = ScheduleDeliveryMode.inPerson;
  MakeupRelationType _makeupRelation = MakeupRelationType.additional;
  final AcademicYear _year = AcademicYear.all;
  final String _majorId = '';
  final String _groupId = '';
  late WeekdayArabic _day;
  late DateTime _eventDate;
  bool _notifyAudience = true;

  @override
  void initState() {
    super.initState();
    _day = widget.initialDay;
    _eventDate = DateTime.now();
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _instructorCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _roomCtrl.dispose();
    _urlCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  String _formatDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final isCancellation = _changeType == ScheduleChangeType.cancellation;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تسجيل محاضرة تعويضية أو تغيير مؤقت',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<ScheduleChangeType>(
                initialValue: _changeType,
                decoration: const InputDecoration(labelText: 'نوع التغيير'),
                items: ScheduleChangeType.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(t.arabicLabel),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _changeType = v);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codeCtrl,
                      decoration: const InputDecoration(labelText: 'رمز المقرر'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'اسم المقرر'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _instructorCtrl,
                decoration: const InputDecoration(labelText: 'اسم المدرس'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _eventDate,
                    firstDate: DateTime.now().subtract(const Duration(days: 7)),
                    lastDate: DateTime.now().add(const Duration(days: 180)),
                  );
                  if (picked != null) {
                    setState(() {
                      _eventDate = picked;
                      _day = WeekdayArabic.todayOrSaturday(picked);
                    });
                  }
                },
                icon: const Icon(Icons.date_range_rounded),
                label: Text(
                  'تاريخ الحدث: ${_formatDate(_eventDate)} (${_day.arabicLabel})',
                ),
              ),
              if (!isCancellation) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _startCtrl,
                        decoration:
                            const InputDecoration(labelText: 'البداية (HH:mm)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _endCtrl,
                        decoration:
                            const InputDecoration(labelText: 'النهاية (HH:mm)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ScheduleDeliveryMode>(
                  initialValue: _deliveryMode,
                  decoration: const InputDecoration(labelText: 'طريقة التقديم'),
                  items: ScheduleDeliveryMode.values
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text(m.arabicLabel),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _deliveryMode = v);
                  },
                ),
                const SizedBox(height: 10),
                if (_deliveryMode == ScheduleDeliveryMode.inPerson)
                  TextField(
                    controller: _roomCtrl,
                    decoration:
                        const InputDecoration(labelText: 'القاعة أو المعمل'),
                  )
                else
                  TextField(
                    controller: _urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'رابط المحاضرة (https://...)',
                    ),
                  ),
              ],
              if (_changeType == ScheduleChangeType.makeupLecture) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<MakeupRelationType>(
                  initialValue: _makeupRelation,
                  decoration: const InputDecoration(labelText: 'نوع التعويض'),
                  items: MakeupRelationType.values
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text(m.arabicLabel),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _makeupRelation = v);
                  },
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _reasonCtrl,
                decoration: InputDecoration(
                  labelText:
                      widget.requireReason ? 'سبب التغيير (إلزامي)' : 'السبب / ملاحظات',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _notifyAudience,
                onChanged: (v) => setState(() => _notifyAudience = v),
                title: const Text('إرسال تنبيه للطلاب المستهدفين'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => widget.onSave(
                        majorId: _majorId,
                        groupId: _groupId,
                        academicYear: _year,
                        courseCode: _codeCtrl.text,
                        courseName: _nameCtrl.text,
                        instructorName: _instructorCtrl.text,
                        changeType: _changeType,
                        status: ScheduleChangeStatus.draft,
                        deliveryMode: _deliveryMode,
                        onlineMeetingUrl: _urlCtrl.text,
                        makeupRelation: _makeupRelation,
                        eventDateMillis: _eventDate.millisecondsSinceEpoch,
                        eventDateLabel: _formatDate(_eventDate),
                        dayOfWeek: _day,
                        newStartTime: _startCtrl.text,
                        newEndTime: _endCtrl.text,
                        newRoom: _roomCtrl.text,
                        sessionType: SessionType.lecture,
                        reason: _reasonCtrl.text,
                        notifyAudience: false,
                      ),
                      child: const Text('حفظ كمسودة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => widget.onSave(
                        majorId: _majorId,
                        groupId: _groupId,
                        academicYear: _year,
                        courseCode: _codeCtrl.text,
                        courseName: _nameCtrl.text,
                        instructorName: _instructorCtrl.text,
                        changeType: _changeType,
                        status: ScheduleChangeStatus.published,
                        deliveryMode: _deliveryMode,
                        onlineMeetingUrl: _urlCtrl.text,
                        makeupRelation: _makeupRelation,
                        eventDateMillis: _eventDate.millisecondsSinceEpoch,
                        eventDateLabel: _formatDate(_eventDate),
                        dayOfWeek: _day,
                        newStartTime: _startCtrl.text,
                        newEndTime: _endCtrl.text,
                        newRoom: _roomCtrl.text,
                        sessionType: SessionType.lecture,
                        reason: _reasonCtrl.text,
                        notifyAudience: _notifyAudience,
                      ),
                      child: const Text('نشر وإشعار'),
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

class _ScheduleTableView extends StatelessWidget {
  const _ScheduleTableView({
    required this.schedulesState,
    required this.canManage,
    required this.onEditEntry,
  });

  final UiState<List<CourseScheduleEntry>> schedulesState;
  final bool canManage;
  final ValueChanged<CourseScheduleEntry> onEditEntry;

  @override
  Widget build(BuildContext context) {
    if (schedulesState is UiLoading<List<CourseScheduleEntry>>) {
      return const Center(child: CircularProgressIndicator());
    }
    if (schedulesState is UiError<List<CourseScheduleEntry>>) {
      return Center(
        child: EmptyAcademicState(
          icon: Icons.error_outline_rounded,
          title: 'تعذر تحميل الجدول',
          subtitle:
              (schedulesState as UiError<List<CourseScheduleEntry>>).message,
        ),
      );
    }
    final all = (schedulesState as UiSuccess<List<CourseScheduleEntry>>).data;
    if (all.isEmpty) {
      return const Center(
        child: EmptyAcademicState(
          icon: Icons.table_rows_rounded,
          title: 'لا توجد حصص في الجدول',
          subtitle: 'لم يتم نشر الجدول الدراسي بعد.',
        ),
      );
    }

    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        for (final day in WeekdayArabic.values) ...[
          () {
            final items = all.where((e) => e.dayOfWeek == day).toList()
              ..sort((a, b) => a.startTime.compareTo(b.startTime));
            if (items.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Row(
                    children: [
                      Text(
                        day.arabicLabel,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '(${items.length})',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _TableRowItem(
                          entry: items[i],
                          onTap:
                              canManage ? () => onEditEntry(items[i]) : null,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );
          }(),
        ],
      ],
    );
  }
}

class _TableRowItem extends StatelessWidget {
  const _TableRowItem({required this.entry, this.onTap});

  final CourseScheduleEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (entry.sessionType) {
      SessionType.lecture => (AppColors.lectureBg, AppColors.lectureFg),
      SessionType.lab => (AppColors.labBg, AppColors.labFg),
      SessionType.tutorial => (AppColors.tutorialBg, AppColors.tutorialFg),
    };
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(width: 5, color: fg),
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            entry.startTime,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                          Text(
                            entry.endTime,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${entry.courseName} (${entry.courseCode})',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            [entry.room, entry.instructorName]
                                .where((s) => s.trim().isNotEmpty)
                                .join(' • '),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    StatusPill(
                      label: entry.sessionType.arabicLabel,
                      bg: bg,
                      fg: fg,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScheduleMatrixView extends StatelessWidget {
  const _ScheduleMatrixView({
    required this.schedulesState,
    this.onTapEntry,
  });

  final UiState<List<CourseScheduleEntry>> schedulesState;
  final ValueChanged<CourseScheduleEntry>? onTapEntry;

  @override
  Widget build(BuildContext context) {
    if (schedulesState is UiLoading<List<CourseScheduleEntry>>) {
      return const Center(child: CircularProgressIndicator());
    }
    if (schedulesState is UiError<List<CourseScheduleEntry>>) {
      return Center(
        child: EmptyAcademicState(
          icon: Icons.error_outline_rounded,
          title: 'تعذر تحميل الشبكة',
          subtitle:
              (schedulesState as UiError<List<CourseScheduleEntry>>).message,
        ),
      );
    }
    final all = (schedulesState as UiSuccess<List<CourseScheduleEntry>>).data;
    if (all.isEmpty) {
      return const Center(
        child: EmptyAcademicState(
          icon: Icons.grid_view_rounded,
          title: 'لا توجد حصص في الجدول',
          subtitle: 'لم يتم نشر الجدول الدراسي بعد.',
        ),
      );
    }

    final theme = Theme.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: WeekdayArabic.values.map((day) {
          final items = all.where((e) => e.dayOfWeek == day).toList()
            ..sort((a, b) => a.startTime.compareTo(b.startTime));
          return Container(
            width: 172,
            margin: const EdgeInsetsDirectional.only(end: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${day.arabicLabel} (${items.length})',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'لا توجد حصص',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else
                  for (final entry in items) ...[
                    () {
                      final (bg, fg) = switch (entry.sessionType) {
                        SessionType.lecture => (
                            AppColors.lectureBg,
                            AppColors.lectureFg
                          ),
                        SessionType.lab => (AppColors.labBg, AppColors.labFg),
                        SessionType.tutorial => (
                            AppColors.tutorialBg,
                            AppColors.tutorialFg
                          ),
                      };
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: bg,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: onTapEntry == null
                                ? null
                                : () => onTapEntry!(entry),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${entry.startTime} - ${entry.endTime}',
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color: fg,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    entry.courseCode,
                                    style:
                                        theme.textTheme.labelMedium?.copyWith(
                                      color: fg,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    entry.courseName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: fg,
                                    ),
                                  ),
                                  if (entry.room.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      entry.room,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: fg.withValues(alpha: 0.8),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }(),
                  ],
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
