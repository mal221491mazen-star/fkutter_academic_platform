import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../../../core/mvc/ui_state.dart';
import '../model/academic_task.dart';
import '../model/task_reminder_service.dart';
import '../model/tasks_model.dart';

class TasksController extends BaseController {
  TasksController({
    required UserProfile initialProfile,
    required String initialDeptId,
    required this.tasksModel,
    required this.onFeedback,
  })  : _profile = initialProfile,
        _selectedDeptId = initialDeptId {
    _resubscribe();
    unawaited(
      TaskReminderService.isEnabled().then((v) {
        _remindersEnabled = v;
        safeNotifyListeners();
      }),
    );
  }

  final TasksModel tasksModel;
  final void Function(String message) onFeedback;

  UserProfile _profile;
  String _selectedDeptId;
  StreamSubscription<List<AcademicTask>>? _tasksSub;

  UiState<List<AcademicTask>> _tasksState = const UiLoading<List<AcademicTask>>();
  UiState<List<AcademicTask>> get tasksState => _tasksState;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  bool _remindersEnabled = true;
  bool get remindersEnabled => _remindersEnabled;

  UploadProgressState _uploadProgress = const UploadProgressState();
  UploadProgressState get uploadProgress => _uploadProgress;

  void updateScope(UserProfile profile, String selectedDeptId) {
    final changed = profile.uid != _profile.uid ||
        profile.role != _profile.role ||
        profile.departmentId != _profile.departmentId ||
        profile.majorId != _profile.majorId ||
        profile.groupId != _profile.groupId ||
        profile.academicYear != _profile.academicYear ||
        selectedDeptId != _selectedDeptId;
    _profile = profile;
    _selectedDeptId = selectedDeptId;
    if (changed) _resubscribe();
  }

  String _resolveStaffDeptId() {
    if (_profile.assignedDepartmentIds.contains(_selectedDeptId)) {
      return _selectedDeptId;
    }
    return _profile.assignedDepartmentIds.isNotEmpty
        ? _profile.assignedDepartmentIds.first
        : '';
  }

  void _resubscribe() {
    _tasksSub?.cancel();
    final Stream<List<AcademicTask>> stream;
    if (_profile.isSystemAdmin) {
      stream = tasksModel.observeAllTasks();
    } else if (_profile.isDepartmentHead ||
        _profile.isDean ||
        _profile.isFacultyMember) {
      final dept = _resolveStaffDeptId();
      stream = dept.isEmpty
          ? Stream.value(const [])
          : tasksModel.observeDepartmentTasks(dept);
    } else {
      stream = tasksModel.observeTasksForStudent(_profile);
    }

    _tasksSub = stream.listen(
      (list) {
        _tasksState = UiSuccess<List<AcademicTask>>(list);
        unawaited(
          TaskReminderService.syncSnapshots(list, enabled: _remindersEnabled),
        );
        safeNotifyListeners();
      },
      onError: (Object error) {
        debugPrint('TasksController error: $error');
        _tasksState = const UiError<List<AcademicTask>>('تعذر تحميل المهام.');
        safeNotifyListeners();
      },
    );
  }

  Future<void> toggleTaskCompleted(AcademicTask task, bool completed) async {
    try {
      await tasksModel.toggleTaskCompleted(
        uid: _profile.uid,
        taskId: task.id,
        completed: completed,
      );
      onFeedback(completed ? 'تم تحديد المهمة كمكتملة' : 'تمت إعادة فتح المهمة');
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    }
  }

  Future<void> toggleReminders(bool enabled) async {
    _remindersEnabled = enabled;
    await TaskReminderService.setEnabled(enabled);
    final s = _tasksState;
    if (s is UiSuccess<List<AcademicTask>>) {
      await TaskReminderService.syncSnapshots(s.data, enabled: enabled);
    }
    onFeedback(
      enabled
          ? 'تم تفعيل تذكيرات المهام قبل 24 ساعة'
          : 'تم إيقاف تذكيرات المهام المحلية',
    );
    safeNotifyListeners();
  }

  Future<void> saveTask({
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
    String groupId = '',
    required AcademicYear academicYear,
    required int dueAtMillis,
    required int points,
    required String instructorName,
    required String submissionMethod,
    List<PostAttachment> attachments = const [],
    bool notifyAudience = true,
    required VoidCallback onSaved,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await tasksModel.saveTaskWithPolicy(
        actor: _profile,
        existingId: existingId,
        title: title,
        description: description,
        courseCode: courseCode,
        courseName: courseName,
        taskType: taskType,
        priority: priority,
        collegeId: collegeId,
        departmentId: departmentId,
        majorId: majorId,
        groupId: groupId,
        academicYear: academicYear,
        dueAtMillis: dueAtMillis,
        points: points,
        instructorName: instructorName,
        submissionMethod: submissionMethod,
        attachments: attachments,
        notifyAudience: notifyAudience,
        onUploadProgress: (p) {
          _uploadProgress = p;
          safeNotifyListeners();
        },
      );
      onFeedback(existingId == null ? 'تم نشر المهمة بنجاح' : 'تم تحديث المهمة');
      onSaved();
    } catch (e) {
      final msg = e is ArgumentError
          ? (e.message?.toString() ?? 'تعذر حفظ المهمة')
          : e.toString().replaceFirst('Bad state: ', '');
      onFeedback(msg);
    } finally {
      _uploadProgress = const UploadProgressState();
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> deleteTask(AcademicTask task) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await tasksModel.deleteTask(actor: _profile, task: task);
      onFeedback('تم حذف المهمة');
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  @override
  void dispose() {
    _tasksSub?.cancel();
    super.dispose();
  }
}
