import 'package:flutter/material.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/storage/attachment_file_manager.dart';
import '../../../core/ui/academic_dropdown_field.dart';
import '../../../core/ui/arabic_date_time_formatter.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../model/academic_task.dart';

enum _TaskFilter { all, pending, urgent, completed, overdue }

class TasksScreen extends StatefulWidget {
  const TasksScreen({
    super.key,
    required this.profile,
    required this.tasksState,
    required this.departments,
    required this.majors,
    required this.studyGroups,
    required this.remindersEnabled,
    required this.isBusy,
    required this.onToggleCompleted,
    required this.onToggleReminders,
    required this.onSaveTask,
    required this.onDeleteTask,
    required this.onFeedback,
  });

  final UserProfile profile;
  final UiState<List<AcademicTask>> tasksState;
  final List<Department> departments;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final bool remindersEnabled;
  final bool isBusy;
  final void Function(AcademicTask task, bool completed) onToggleCompleted;
  final ValueChanged<bool> onToggleReminders;
  final Future<void> Function({
    String? existingId,
    required String title,
    required String description,
    required String courseCode,
    required String courseName,
    required AcademicTaskType taskType,
    required TaskPriority priority,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId,
    required AcademicYear academicYear,
    required int dueAtMillis,
    required int points,
    required String instructorName,
    required String submissionMethod,
    List<PostAttachment> attachments,
    bool notifyAudience,
    required VoidCallback onSaved,
  }) onSaveTask;
  final ValueChanged<AcademicTask> onDeleteTask;
  final ValueChanged<String> onFeedback;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  _TaskFilter _filter = _TaskFilter.all;
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _canCreate =>
      widget.profile.isSystemAdmin ||
      widget.profile.isDepartmentHead ||
      (widget.profile.isDean &&
          widget.profile.canManageContentAndSchedules &&
          widget.profile.hasActiveDelegation()) ||
      (widget.profile.isFacultyMember &&
          widget.profile.assignedCourseCodes.isNotEmpty);

  List<AcademicTask> _applyFilter(List<AcademicTask> all) {
    final q = _searchCtrl.text.trim().toLowerCase();
    return all.where((t) {
      final statusOk = switch (_filter) {
        _TaskFilter.all => true,
        _TaskFilter.pending => !t.completed,
        _TaskFilter.urgent => !t.completed &&
            !t.isOverdue() &&
            t.dueAtMillis > 0 &&
            (t.dueAtMillis - DateTime.now().millisecondsSinceEpoch) <=
                const Duration(hours: 48).inMilliseconds,
        _TaskFilter.completed => t.completed,
        _TaskFilter.overdue => t.isOverdue(),
      };
      if (!statusOk) return false;
      if (q.isEmpty) return true;
      return t.title.toLowerCase().contains(q) ||
          t.courseCode.toLowerCase().contains(q) ||
          t.courseName.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final allTasks = widget.tasksState is UiSuccess<List<AcademicTask>>
        ? (widget.tasksState as UiSuccess<List<AcademicTask>>).data
        : const <AcademicTask>[];
    final completedCount = allTasks.where((t) => t.completed).length;
    final overdueCount = allTasks.where((t) => t.isOverdue()).length;
    final progress =
        allTasks.isEmpty ? 0.0 : completedCount / allTasks.length;

    return Stack(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
                                    'المهام والواجبات الأكاديمية',
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'مكتمل $completedCount من ${allTasks.length} • متأخرة: $overdueCount',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color:
                                          Colors.white.withValues(alpha: 0.9),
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
                              child: Text(
                                '${(progress * 100).round()}%',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 7,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.24),
                            valueColor:
                                AlwaysStoppedAnimation<Color>(scheme.secondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: AcademicPillSearchBar(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    placeholderText: 'ابحث باسم المهمة أو رمز المقرر...',
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: Row(
                    children: [
                      const Icon(Icons.notifications_active_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'تذكير محلي قبل 24 ساعة من موعد التسليم',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      Switch(
                        value: widget.remindersEnabled,
                        onChanged: widget.onToggleReminders,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      FilterChip(
                        selected: _filter == _TaskFilter.all,
                        label: const Text('الكل'),
                        onSelected: (_) =>
                            setState(() => _filter = _TaskFilter.all),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        selected: _filter == _TaskFilter.pending,
                        label: const Text('قيد التنفيذ'),
                        onSelected: (_) =>
                            setState(() => _filter = _TaskFilter.pending),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        selected: _filter == _TaskFilter.urgent,
                        label: const Text('عاجلة'),
                        onSelected: (_) =>
                            setState(() => _filter = _TaskFilter.urgent),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        selected: _filter == _TaskFilter.completed,
                        label: const Text('المكتملة'),
                        onSelected: (_) =>
                            setState(() => _filter = _TaskFilter.completed),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        selected: _filter == _TaskFilter.overdue,
                        label: const Text('المتأخرة'),
                        onSelected: (_) =>
                            setState(() => _filter = _TaskFilter.overdue),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: switch (widget.tasksState) {
                    UiLoading<List<AcademicTask>>() => const Center(
                        child: CircularProgressIndicator(),
                      ),
                    UiError<List<AcademicTask>>(:final message) => Center(
                        child: EmptyAcademicState(
                          icon: Icons.assignment_outlined,
                          title: 'تعذر تحميل المهام',
                          subtitle: message,
                        ),
                      ),
                    UiSuccess<List<AcademicTask>>(:final data) => () {
                        final filtered = _applyFilter(data);
                        if (filtered.isEmpty) {
                          return const Center(
                            child: EmptyAcademicState(
                              icon: Icons.assignment_outlined,
                              title: 'لا توجد مهام مطابقة',
                              subtitle:
                                  'ستظهر هنا التكاليف والمشاريع ومواعيد الاختبارات الموجهة لك.',
                            ),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, idx) {
                            final task = filtered[idx];
                            final isOverdue = task.isOverdue();
                            final (bg, fg) = switch (task.priority) {
                              TaskPriority.high => (
                                  AppColors.statusRejectedBg,
                                  AppColors.statusRejectedFg,
                                ),
                              TaskPriority.medium => (
                                  AppColors.statusPendingBg,
                                  AppColors.statusPendingFg,
                                ),
                              TaskPriority.low => (
                                  AppColors.statusNeutralBg,
                                  AppColors.statusNeutralFg,
                                ),
                            };
                            return Card(
                              key: Key('task_card_${task.id}'),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Checkbox(
                                          key: Key('task_check_${task.id}'),
                                          value: task.completed,
                                          onChanged: (v) =>
                                              widget.onToggleCompleted(
                                            task,
                                            v ?? false,
                                          ),
                                        ),
                                        Expanded(
                                          child: Text(
                                            task.title,
                                            style: theme.textTheme.titleMedium
                                                ?.copyWith(
                                              decoration: task.completed
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        StatusPill(
                                          label: task.priority.arabicLabel,
                                          bg: bg,
                                          fg: fg,
                                        ),
                                      ],
                                    ),
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(
                                        start: 12,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${task.courseName}${task.courseCode.isNotEmpty ? " (${task.courseCode})" : ""} • ${task.taskType.arabicLabel}',
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                              color: scheme.primary,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            task.description,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 6,
                                            children: [
                                              StatusPill(
                                                label: ArabicDateTimeFormatter
                                                    .formatRelativeDue(
                                                  task.dueAtMillis,
                                                ),
                                                bg: isOverdue
                                                    ? AppColors.statusRejectedBg
                                                    : AppColors
                                                        .academicTealContainer,
                                                fg: isOverdue
                                                    ? AppColors.statusRejectedFg
                                                    : AppColors
                                                        .onAcademicTealContainer,
                                              ),
                                              if (task.points > 0)
                                                StatusPill(
                                                  label: '${task.points} درجة',
                                                  bg: AppColors.warmGoldSoft,
                                                  fg: AppColors
                                                      .onWarmGoldContainer,
                                                ),
                                            ],
                                          ),
                                          if (task.attachments.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Wrap(
                                              spacing: 6,
                                              children: [
                                                for (final att
                                                    in task.attachments)
                                                  ActionChip(
                                                    avatar: const Icon(
                                                      Icons.attach_file_rounded,
                                                      size: 16,
                                                    ),
                                                    label: Text(att.fileName),
                                                    onPressed: () async {
                                                      try {
                                                        final f = await AttachmentFileManager
                                                            .ensureLocalAttachmentFile(
                                                          att,
                                                        );
                                                        final err =
                                                            await AttachmentFileManager
                                                                .openFile(
                                                          f,
                                                          mimeType: att.mimeType,
                                                        );
                                                        if (err != null) {
                                                          widget.onFeedback(err);
                                                        }
                                                      } catch (e) {
                                                        widget.onFeedback(
                                                          'تعذر فتح المرفق: $e',
                                                        );
                                                      }
                                                    },
                                                  ),
                                              ],
                                            ),
                                          ],
                                          if (widget.profile.canManageCourse(
                                            task.departmentId,
                                            task.courseCode,
                                          )) ...[
                                            const SizedBox(height: 6),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.end,
                                              children: [
                                                TextButton.icon(
                                                  onPressed: () =>
                                                      widget.onDeleteTask(task),
                                                  icon: const Icon(
                                                    Icons.delete_outline_rounded,
                                                    size: 18,
                                                  ),
                                                  label: const Text('حذف'),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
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
        if (_canCreate)
          PositionedDirectional(
            end: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              key: const Key('create_task_fab'),
              onPressed: () => _openTaskDialog(context),
              icon: const Icon(Icons.add_task_rounded),
              label: const Text('مهمة جديدة'),
            ),
          ),
      ],
    );
  }

  Future<void> _openTaskDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => _CreateTaskDialog(
        profile: widget.profile,
        departments: widget.departments,
        majors: widget.majors,
        studyGroups: widget.studyGroups,
        isBusy: widget.isBusy,
        onSave: widget.onSaveTask,
      ),
    );
  }
}

class _CreateTaskDialog extends StatefulWidget {
  const _CreateTaskDialog({
    required this.profile,
    required this.departments,
    required this.majors,
    required this.studyGroups,
    required this.isBusy,
    required this.onSave,
  });

  final UserProfile profile;
  final List<Department> departments;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final bool isBusy;
  final Future<void> Function({
    String? existingId,
    required String title,
    required String description,
    required String courseCode,
    required String courseName,
    required AcademicTaskType taskType,
    required TaskPriority priority,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId,
    required AcademicYear academicYear,
    required int dueAtMillis,
    required int points,
    required String instructorName,
    required String submissionMethod,
    List<PostAttachment> attachments,
    bool notifyAudience,
    required VoidCallback onSaved,
  }) onSave;

  @override
  State<_CreateTaskDialog> createState() => _CreateTaskDialogState();
}

class _CreateTaskDialogState extends State<_CreateTaskDialog> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _courseCodeCtrl = TextEditingController();
  final _courseNameCtrl = TextEditingController();
  final _pointsCtrl = TextEditingController(text: '10');
  late String _deptId;
  AcademicTaskType _type = AcademicTaskType.assignment;
  TaskPriority _priority = TaskPriority.medium;
  final AcademicYear _year = AcademicYear.all;
  DateTime _dueDate = DateTime.now().add(const Duration(days: 7));

  @override
  void initState() {
    super.initState();
    _deptId = widget.profile.assignedDepartmentIds.isNotEmpty
        ? widget.profile.assignedDepartmentIds.first
        : (widget.departments.isNotEmpty ? widget.departments.first.id : '');
    if (widget.profile.isFacultyMember &&
        widget.profile.assignedCourseCodes.isNotEmpty) {
      _courseCodeCtrl.text = widget.profile.assignedCourseCodes.first;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _courseCodeCtrl.dispose();
    _courseNameCtrl.dispose();
    _pointsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dept =
        widget.departments.where((d) => d.id == _deptId).firstOrNull;

    return AlertDialog(
      title: const Text('إضافة مهمة أكاديمية'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'عنوان المهمة'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _courseNameCtrl,
              decoration: const InputDecoration(labelText: 'اسم المقرر'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _courseCodeCtrl,
              decoration: const InputDecoration(labelText: 'رمز المقرر'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descCtrl,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'تفاصيل المهمة'),
            ),
            const SizedBox(height: 10),
            AcademicDropdownField(
              label: 'نوع المهمة',
              selectedValue: _type.wireName,
              options: AcademicTaskType.values
                  .map((t) => (id: t.wireName, title: t.arabicLabel))
                  .toList(),
              onOptionSelected: (raw) =>
                  setState(() => _type = AcademicTaskType.fromRaw(raw)),
            ),
            const SizedBox(height: 10),
            AcademicDropdownField(
              label: 'الأولوية',
              selectedValue: _priority.wireName,
              options: TaskPriority.values
                  .map((p) => (id: p.wireName, title: p.arabicLabel))
                  .toList(),
              onOptionSelected: (raw) =>
                  setState(() => _priority = TaskPriority.fromRaw(raw)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _pointsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الدرجة'),
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('موعد التسليم'),
              subtitle: Text(
                ArabicDateTimeFormatter.formatDate(
                  _dueDate.millisecondsSinceEpoch,
                ),
              ),
              trailing: const Icon(Icons.calendar_today_rounded),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _dueDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) setState(() => _dueDate = picked);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: widget.isBusy
              ? null
              : () => widget.onSave(
                    title: _titleCtrl.text,
                    description: _descCtrl.text,
                    courseCode: _courseCodeCtrl.text,
                    courseName: _courseNameCtrl.text,
                    taskType: _type,
                    priority: _priority,
                    collegeId: dept?.collegeId ?? widget.profile.collegeId,
                    departmentId: _deptId,
                    majorId: '',
                    academicYear: _year,
                    dueAtMillis: _dueDate.millisecondsSinceEpoch,
                    points: int.tryParse(_pointsCtrl.text.trim()) ?? 0,
                    instructorName: widget.profile.displayName,
                    submissionMethod: 'منصة القسم',
                    onSaved: () => Navigator.of(context).pop(),
                  ),
          child: const Text('نشر المهمة'),
        ),
      ],
    );
  }
}
