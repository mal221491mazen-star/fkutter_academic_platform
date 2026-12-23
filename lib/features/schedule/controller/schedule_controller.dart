import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/spreadsheet/spreadsheet_parser.dart';
import '../model/course_schedule_entry.dart';
import '../model/schedule_calendar_exporter.dart';
import '../model/schedule_exception.dart';
import '../model/schedule_import_analyzer.dart';
import '../model/schedule_model.dart';
import '../model/schedule_pdf_exporter.dart';

class ScheduleController extends BaseController {
  ScheduleController({
    required UserProfile initialProfile,
    required String initialDeptId,
    required this.scheduleModel,
    required this.onFeedback,
    this.approvedUsersProvider = _emptyUsers,
    this.departmentRosterProvider = _emptyRoster,
  })  : _profile = initialProfile,
        _selectedDeptId = initialDeptId {
    _resubscribe();
  }

  static List<UserProfile> _emptyUsers() => const [];
  static List<StudentRosterEntry> _emptyRoster() => const [];

  final ScheduleModel scheduleModel;
  final void Function(String message) onFeedback;
  final List<UserProfile> Function() approvedUsersProvider;
  final List<StudentRosterEntry> Function() departmentRosterProvider;

  UserProfile _profile;
  String _selectedDeptId;
  StreamSubscription<List<CourseScheduleEntry>>? _schedulesSub;
  StreamSubscription<List<ScheduleException>>? _exceptionsSub;

  UiState<List<CourseScheduleEntry>> _schedulesState =
      const UiLoading<List<CourseScheduleEntry>>();
  UiState<List<CourseScheduleEntry>> get schedulesState => _schedulesState;

  UiState<List<ScheduleException>> _exceptionsState =
      const UiLoading<List<ScheduleException>>();
  UiState<List<ScheduleException>> get exceptionsState => _exceptionsState;

  WeekdayArabic _selectedDay = WeekdayArabic.todayOrSaturday();
  WeekdayArabic get selectedDay => _selectedDay;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  ScheduleImportUiState _importState = const ScheduleImportUiState();
  ScheduleImportUiState get importState => _importState;

  void selectDay(WeekdayArabic day) {
    if (_selectedDay == day) return;
    _selectedDay = day;
    safeNotifyListeners();
  }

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

  String resolveActiveManagementDeptId(List<Department> departments) {
    if (_profile.isSystemAdmin) {
      if (_selectedDeptId.trim().isNotEmpty) return _selectedDeptId;
      if (_profile.departmentId.trim().isNotEmpty) return _profile.departmentId;
      return departments.isNotEmpty ? departments.first.id : '';
    }
    if (_profile.isDepartmentHead ||
        _profile.isDean ||
        _profile.isFacultyMember) {
      return _resolveStaffDeptId();
    }
    return _profile.departmentId;
  }

  void _resubscribe() {
    _schedulesSub?.cancel();
    _exceptionsSub?.cancel();

    final Stream<List<CourseScheduleEntry>> schedStream;
    final Stream<List<ScheduleException>> excStream;

    if (_profile.isSystemAdmin) {
      schedStream = scheduleModel.observeAllSchedules();
      excStream = scheduleModel.observeAllScheduleExceptions();
    } else if (_profile.isDepartmentHead ||
        _profile.isDean ||
        _profile.isFacultyMember) {
      final dept = _resolveStaffDeptId();
      if (dept.isEmpty) {
        schedStream = Stream.value(const []);
        excStream = Stream.value(const []);
      } else {
        schedStream = scheduleModel.observeDepartmentSchedule(dept);
        excStream = scheduleModel.observeDepartmentScheduleExceptions(
          dept,
          includeClosed: true,
        );
      }
    } else {
      schedStream = scheduleModel.observeStudentSchedule(_profile);
      excStream = scheduleModel.observeStudentScheduleExceptions(_profile);
    }

    _schedulesSub = schedStream.listen(
      (list) {
        _schedulesState = UiSuccess<List<CourseScheduleEntry>>(list);
        safeNotifyListeners();
      },
      onError: (Object error) {
        debugPrint('ScheduleController schedules error: $error');
        _schedulesState =
            const UiError<List<CourseScheduleEntry>>('تعذر تحميل الجدول الدراسي.');
        safeNotifyListeners();
      },
    );

    _exceptionsSub = excStream.listen(
      (list) {
        _exceptionsState = UiSuccess<List<ScheduleException>>(list);
        safeNotifyListeners();
      },
      onError: (Object error) {
        debugPrint('ScheduleController exceptions error: $error');
        _exceptionsState = const UiError<List<ScheduleException>>(
          'تعذر تحميل المحاضرات التعويضية والتغييرات المؤقتة.',
        );
        safeNotifyListeners();
      },
    );
  }

  Future<bool> saveScheduleEntry({
    String? existingId,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    required WeekdayArabic dayOfWeek,
    required String startTime,
    required String endTime,
    required String courseCode,
    required String courseName,
    required String instructorName,
    required String room,
    required SessionType sessionType,
    String academicTerm = 'الفصل الحالي',
    String notes = '',
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      final entry = CourseScheduleEntry(
        id: existingId ?? '',
        collegeId: collegeId.trim().isEmpty ? 'col_eng' : collegeId.trim(),
        departmentId: departmentId,
        majorId: majorId,
        groupId: groupId,
        academicYear: academicYear,
        dayOfWeek: dayOfWeek,
        startTime: startTime.trim(),
        endTime: endTime.trim(),
        courseCode: courseCode,
        courseName: courseName,
        instructorName: instructorName,
        room: room,
        sessionType: sessionType,
        academicTerm:
            academicTerm.trim().isEmpty ? 'الفصل الحالي' : academicTerm.trim(),
        notes: notes,
      );
      await scheduleModel.saveScheduleEntryWithPolicy(
        actor: _profile,
        entry: entry,
        isNew: existingId == null || existingId.trim().isEmpty,
      );
      onFeedback(
        existingId == null || existingId.trim().isEmpty
            ? 'تمت إضافة الحصة للجدول بنجاح'
            : 'تم تحديث بيانات الحصة',
      );
      return true;
    } catch (e) {
      onFeedback(
        e.toString().replaceFirst('Bad state: ', '').replaceFirst('Invalid argument(s): ', ''),
      );
      return false;
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> deleteScheduleEntry(CourseScheduleEntry entry) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await scheduleModel.deleteScheduleEntryWithPolicy(
        actor: _profile,
        entry: entry,
      );
      onFeedback('تمت أرشفة الحصة من الجدول');
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<bool> saveScheduleException({
    String? existingId,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    String linkedScheduleId = '',
    required String courseCode,
    required String courseName,
    required String instructorName,
    required ScheduleChangeType changeType,
    required ScheduleChangeStatus status,
    required ScheduleDeliveryMode deliveryMode,
    String onlineMeetingUrl = '',
    MakeupRelationType makeupRelation = MakeupRelationType.additional,
    required int eventDateMillis,
    required String eventDateLabel,
    required WeekdayArabic dayOfWeek,
    String originalTimeRange = '',
    String originalRoom = '',
    String newStartTime = '',
    String newEndTime = '',
    String newRoom = '',
    SessionType sessionType = SessionType.lecture,
    String reason = '',
    required List<Department> departments,
    bool notifyAudience = true,
  }) async {
    Department? dept;
    for (final d in departments) {
      if (d.id == departmentId) {
        dept = d;
        break;
      }
    }
    final requireReason = dept?.requireScheduleChangeReason ?? false;

    _isBusy = true;
    safeNotifyListeners();
    try {
      final isNew = existingId == null || existingId.trim().isEmpty;
      await scheduleModel.saveScheduleExceptionWithPolicy(
        actor: _profile,
        existingId: existingId,
        collegeId: collegeId,
        departmentId: departmentId,
        majorId: majorId,
        groupId: groupId,
        academicYear: academicYear,
        linkedScheduleId: linkedScheduleId,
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
        originalTimeRange: originalTimeRange,
        originalRoom: originalRoom,
        newStartTime: newStartTime,
        newEndTime: newEndTime,
        newRoom: newRoom,
        sessionType: sessionType,
        reason: reason,
        requireReasonByPolicy: requireReason,
        notifyAudience: notifyAudience,
      );
      if (status == ScheduleChangeStatus.draft) {
        onFeedback('تم حفظ المحاضرة التعويضية كمسودة بنجاح');
      } else if (isNew &&
          notifyAudience &&
          status == ScheduleChangeStatus.published) {
        onFeedback('تم نشر المحاضرة التعويضية وإرسال تنبيه للطلاب');
      } else if (isNew) {
        onFeedback('تم حفظ ${changeType.arabicLabel} بنجاح');
      } else {
        onFeedback('تم تحديث ${changeType.arabicLabel} بنجاح');
      }
      return true;
    } catch (e) {
      onFeedback(
        e.toString().replaceFirst('Bad state: ', '').replaceFirst('Invalid argument(s): ', ''),
      );
      return false;
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> updateScheduleExceptionStatus(
    ScheduleException exception,
    ScheduleChangeStatus newStatus, {
    bool notifyAudience = false,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await scheduleModel.updateScheduleExceptionStatusWithPolicy(
        actor: _profile,
        exception: exception,
        newStatus: newStatus,
        notifyAudience: notifyAudience,
      );
      onFeedback(
        'تم تغيير حالة ${exception.changeType.arabicLabel} إلى «${newStatus.arabicLabel}»',
      );
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> seedSampleSchedule(List<Department> departments) async {
    final scopedDept = _profile.isSystemAdmin
        ? null
        : resolveActiveManagementDeptId(departments);
    final checkDept = scopedDept ?? resolveActiveManagementDeptId(departments);
    if (!_profile.canManageDepartment(checkDept)) {
      onFeedback('ليست لديك صلاحية تهيئة جدول هذا القسم.');
      return;
    }
    _isBusy = true;
    safeNotifyListeners();
    try {
      await scheduleModel.seedInitialScheduleIfEmpty(
        creatorUid: _profile.uid,
        departmentId: scopedDept,
      );
      onFeedback('تمت تهيئة الجدول الدراسي النموذجي بنجاح');
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> pickAndLoadImportFile({
    required String targetDepartmentId,
    required List<Department> departments,
    required List<Major> majors,
    required List<StudyGroup> studyGroups,
    String defaultAcademicTerm = 'الفصل الحالي',
  }) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv', 'tsv'],
      );
      if (files.isEmpty) return;
      final picked = files.first;
      final path = picked.path;
      if (path == null || path.isEmpty) {
        onFeedback('تعذر قراءة مسار الملف المختار.');
        return;
      }
      final bytes = await File(path).readAsBytes();
      await loadImportBytes(
        fileName: picked.name,
        bytes: bytes,
        targetDepartmentId: targetDepartmentId,
        departments: departments,
        majors: majors,
        studyGroups: studyGroups,
        defaultAcademicTerm: defaultAcademicTerm,
      );
    } catch (e) {
      _importState = _importState.copyWith(
        isParsing: false,
        parseError: 'تعذر فتح الملف: $e',
      );
      safeNotifyListeners();
    }
  }

  Future<void> loadImportBytes({
    required String fileName,
    required Uint8List bytes,
    required String targetDepartmentId,
    required List<Department> departments,
    required List<Major> majors,
    required List<StudyGroup> studyGroups,
    String defaultAcademicTerm = 'الفصل الحالي',
  }) async {
    _importState = _importState.copyWith(
      isParsing: true,
      clearParseError: true,
      clearCommitResult: true,
    );
    safeNotifyListeners();
    try {
      final parsed = SpreadsheetParser.parse(fileName, bytes);
      final s = _schedulesState;
      final existing =
          s is UiSuccess<List<CourseScheduleEntry>> ? s.data : const <CourseScheduleEntry>[];
      final analysis = ScheduleImportAnalyzer.analyze(
        spreadsheet: parsed,
        actor: _profile,
        authorizedDepartmentId: targetDepartmentId,
        departments: departments,
        majors: majors,
        groups: studyGroups,
        existingSchedules: existing,
        defaultAcademicTerm: defaultAcademicTerm,
      );

      final impacted = analysis.publishableEntries
          .map((r) => r.resolvedEntry)
          .whereType<CourseScheduleEntry>()
          .toList();
      final groups = impacted.map((e) => e.groupId).toSet();
      final majorsSet = impacted.map((e) => e.majorId).toSet();
      final years = impacted.map((e) => e.academicYear).toSet();
      final audienceCount = AcademicPost.estimateTargetAudienceCount(
        departmentId: targetDepartmentId,
        majorId: majorsSet.length == 1 ? majorsSet.first : '',
        groupId: groups.length == 1 ? groups.first : '',
        academicYear: years.length == 1 ? years.first : AcademicYear.all,
        approvedUsers: approvedUsersProvider(),
        roster: departmentRosterProvider(),
      );

      _importState = ScheduleImportUiState(
        isParsing: false,
        analysis: analysis,
        estimatedAudienceCount: audienceCount,
      );
    } catch (e) {
      _importState = ScheduleImportUiState(
        isParsing: false,
        parseError:
            e.toString().replaceFirst('Invalid argument(s): ', ''),
      );
    }
    safeNotifyListeners();
  }

  void clearImportPreview() {
    _importState = const ScheduleImportUiState();
    safeNotifyListeners();
  }

  Future<bool> commitScheduleImport({
    required String targetDepartmentId,
    required List<Department> departments,
    required bool sendNotification,
    required String notificationTitle,
    required String notificationBody,
  }) async {
    final analysis = _importState.analysis;
    if (analysis == null) return false;
    Department? dept;
    for (final d in departments) {
      if (d.id == targetDepartmentId) {
        dept = d;
        break;
      }
    }
    final collegeId = dept?.collegeId ??
        (_profile.collegeId.trim().isEmpty ? 'col_eng' : _profile.collegeId);

    _importState = _importState.copyWith(
      isCommitting: true,
      clearParseError: true,
    );
    safeNotifyListeners();
    try {
      final res = await scheduleModel.commitScheduleImportWithNotification(
        actor: _profile,
        authorizedDepartmentId: targetDepartmentId,
        collegeId: collegeId,
        preview: analysis,
        sendNotification: sendNotification,
        customNotificationTitle: notificationTitle,
        customNotificationBody: notificationBody,
        approvedDepartmentUsers: approvedUsersProvider(),
        departmentRoster: departmentRosterProvider(),
      );
      _importState = ScheduleImportUiState(
        isCommitting: false,
        commitResult: res,
      );
      final batch = res.batchOutcome;
      final baseMsg =
          'تم حفظ الجدول: مضاف ${batch.createdCount}، محدّث ${batch.updatedCount}';
      final tailMsg = !res.dispatchAttempted
          ? ''
          : (res.dispatchSucceeded
              ? ' • تم إرسال الإشعار بنجاح'
              : ' • ${res.dispatchErrorMessage ?? "فشل إرسال الإشعار"}');
      onFeedback(baseMsg + tailMsg);
      safeNotifyListeners();
      return true;
    } catch (e) {
      final msg = e
          .toString()
          .replaceFirst('Bad state: ', '')
          .replaceFirst('Invalid argument(s): ', '');
      _importState = _importState.copyWith(
        isCommitting: false,
        parseError: msg,
      );
      onFeedback(msg);
      safeNotifyListeners();
      return false;
    }
  }

  Future<void> exportScheduleIcs(String calendarName) async {
    final s = _schedulesState;
    final entries = s is UiSuccess<List<CourseScheduleEntry>>
        ? s.data
        : const <CourseScheduleEntry>[];
    final exS = _exceptionsState;
    final exceptions = exS is UiSuccess<List<ScheduleException>>
        ? exS.data
        : const <ScheduleException>[];
    if (entries.isEmpty && exceptions.isEmpty) {
      onFeedback('لا توجد حصص أو استثناءات لتصديرها.');
      return;
    }
    try {
      final ics = ScheduleCalendarExporter.buildCalendarIcs(
        entries: entries,
        exceptions: exceptions,
        calendarName: calendarName,
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}schedule.ics');
      await file.writeAsString(ics);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/calendar')],
          subject: calendarName,
        ),
      );
    } catch (e) {
      onFeedback('تعذر تصدير ملف التقويم: $e');
    }
  }

  Future<void> exportSchedulePdf(String title) async {
    final s = _schedulesState;
    final entries = s is UiSuccess<List<CourseScheduleEntry>>
        ? s.data
        : const <CourseScheduleEntry>[];
    final exS = _exceptionsState;
    final exceptions = exS is UiSuccess<List<ScheduleException>>
        ? exS.data
        : const <ScheduleException>[];
    if (entries.isEmpty && exceptions.isEmpty) {
      onFeedback('لا توجد حصص أو استثناءات لتصديرها.');
      return;
    }
    try {
      final bytes = await SchedulePdfExporter.buildSchedulePdfBytes(
        title: title,
        entries: entries,
        exceptions: exceptions,
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}schedule.pdf');
      await file.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          subject: title,
        ),
      );
    } catch (e) {
      onFeedback('تعذر تصدير ملف PDF: $e');
    }
  }

  @override
  void dispose() {
    _schedulesSub?.cancel();
    _exceptionsSub?.cancel();
    super.dispose();
  }
}
