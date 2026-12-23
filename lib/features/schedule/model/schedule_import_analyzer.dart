import 'package:flutter/foundation.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/spreadsheet/academic_lookup_helper.dart';
import '../../../core/spreadsheet/import_security_hasher.dart';
import '../../../core/spreadsheet/spreadsheet_parser.dart';
import 'course_schedule_entry.dart';

enum ScheduleImportRowStatus {
  newEntry('حصة جديدة'),
  updateProposed('تحديث حصة قائمة'),
  unchanged('مطابقة بدون تغيير'),
  conflict('تعارض زمني / قاعة / مدرس'),
  duplicateInFile('مكرر داخل الملف'),
  error('خطأ في البيانات');

  const ScheduleImportRowStatus(this.arabicLabel);

  final String arabicLabel;
}

@immutable
class ScheduleConflictWarning {
  const ScheduleConflictWarning({
    required this.typeLabel,
    required this.message,
  });

  final String typeLabel;
  final String message;
}

@immutable
class AnalyzedScheduleImportRow {
  const AnalyzedScheduleImportRow({
    required this.rowNumber,
    required this.rawCourseCode,
    required this.rawCourseName,
    required this.rawDepartment,
    required this.rawMajor,
    required this.rawGroup,
    required this.rawAcademicYear,
    required this.rawDay,
    required this.rawStartTime,
    required this.rawEndTime,
    required this.rawInstructor,
    required this.rawRoom,
    required this.rawSessionType,
    required this.rawTerm,
    this.resolvedEntry,
    this.matchedExistingId,
    required this.status,
    this.errors = const [],
    this.conflicts = const [],
    this.diffSummary = '',
  });

  final int rowNumber;
  final String rawCourseCode;
  final String rawCourseName;
  final String rawDepartment;
  final String rawMajor;
  final String rawGroup;
  final String rawAcademicYear;
  final String rawDay;
  final String rawStartTime;
  final String rawEndTime;
  final String rawInstructor;
  final String rawRoom;
  final String rawSessionType;
  final String rawTerm;
  final CourseScheduleEntry? resolvedEntry;
  final String? matchedExistingId;
  final ScheduleImportRowStatus status;
  final List<String> errors;
  final List<ScheduleConflictWarning> conflicts;
  final String diffSummary;

  bool get isPublishable =>
      resolvedEntry != null &&
      (status == ScheduleImportRowStatus.newEntry ||
          status == ScheduleImportRowStatus.updateProposed);

  AnalyzedScheduleImportRow copyWith({
    CourseScheduleEntry? resolvedEntry,
    String? matchedExistingId,
    ScheduleImportRowStatus? status,
    List<ScheduleConflictWarning>? conflicts,
    String? diffSummary,
  }) =>
      AnalyzedScheduleImportRow(
        rowNumber: rowNumber,
        rawCourseCode: rawCourseCode,
        rawCourseName: rawCourseName,
        rawDepartment: rawDepartment,
        rawMajor: rawMajor,
        rawGroup: rawGroup,
        rawAcademicYear: rawAcademicYear,
        rawDay: rawDay,
        rawStartTime: rawStartTime,
        rawEndTime: rawEndTime,
        rawInstructor: rawInstructor,
        rawRoom: rawRoom,
        rawSessionType: rawSessionType,
        rawTerm: rawTerm,
        resolvedEntry: resolvedEntry ?? this.resolvedEntry,
        matchedExistingId: matchedExistingId ?? this.matchedExistingId,
        status: status ?? this.status,
        errors: errors,
        conflicts: conflicts ?? this.conflicts,
        diffSummary: diffSummary ?? this.diffSummary,
      );
}

@immutable
class ScheduleImportAnalysis {
  const ScheduleImportAnalysis({
    required this.fileName,
    required this.formatLabel,
    required this.sheetName,
    required this.targetDepartmentId,
    required this.rows,
    this.missingRequiredColumns = const [],
  });

  final String fileName;
  final String formatLabel;
  final String sheetName;
  final String targetDepartmentId;
  final List<AnalyzedScheduleImportRow> rows;
  final List<String> missingRequiredColumns;

  int get totalRows => rows.length;
  int get newCount =>
      rows.where((r) => r.status == ScheduleImportRowStatus.newEntry).length;
  int get updateCount => rows
      .where((r) => r.status == ScheduleImportRowStatus.updateProposed)
      .length;
  int get unchangedCount =>
      rows.where((r) => r.status == ScheduleImportRowStatus.unchanged).length;
  int get conflictCount =>
      rows.where((r) => r.status == ScheduleImportRowStatus.conflict).length;
  int get duplicateCount => rows
      .where((r) => r.status == ScheduleImportRowStatus.duplicateInFile)
      .length;
  int get errorCount =>
      rows.where((r) => r.status == ScheduleImportRowStatus.error).length;
  List<AnalyzedScheduleImportRow> get publishableEntries =>
      rows.where((r) => r.isPublishable).toList();
}

/// Validates spreadsheet schedule rows and detects room, instructor, and group+year conflicts.
/// Ported verbatim from Kotlin `features/schedule/model/ScheduleImportAnalyzer.kt`.
abstract final class ScheduleImportAnalyzer {
  static ScheduleImportAnalysis analyze({
    required ParsedSpreadsheet spreadsheet,
    required UserProfile actor,
    required String authorizedDepartmentId,
    required List<Department> departments,
    required List<Major> majors,
    required List<StudyGroup> groups,
    required List<CourseScheduleEntry> existingSchedules,
    String defaultAcademicTerm = 'الفصل الحالي',
  }) {
    final headerMap = _mapHeaders(spreadsheet.headers);
    final missingCols = <String>[
      if (headerMap['courseCode'] == null) 'رمز المقرر',
      if (headerMap['courseName'] == null) 'اسم المقرر',
      if (headerMap['department'] == null) 'القسم',
      if (headerMap['academicYear'] == null) 'السنة الدراسية',
      if (headerMap['dayOfWeek'] == null) 'اليوم',
      if (headerMap['startTime'] == null) 'وقت البداية',
      if (headerMap['endTime'] == null) 'وقت النهاية',
      if (headerMap['room'] == null) 'القاعة أو المختبر',
    ];

    if (missingCols.isNotEmpty) {
      return ScheduleImportAnalysis(
        fileName: spreadsheet.fileName,
        formatLabel: spreadsheet.formatLabel,
        sheetName: spreadsheet.sheetName,
        targetDepartmentId: authorizedDepartmentId,
        rows: const [],
        missingRequiredColumns: missingCols,
      );
    }

    final pendingEntries = <({int rowNumber, CourseScheduleEntry entry})>[];
    final seenSignatures = <String, int>{};
    final draftRows = <AnalyzedScheduleImportRow>[];

    for (final row in spreadsheet.rows) {
      String cell(String key) {
        final idx = headerMap[key];
        if (idx == null || idx >= row.cells.length) return '';
        return row.cells[idx].trim();
      }

      final rawCode = cell('courseCode').toUpperCase();
      final rawName = cell('courseName');
      final rawDept = cell('department');
      final rawMajor = cell('major');
      final rawGroup = cell('group');
      final rawYear = cell('academicYear');
      final rawDay = cell('dayOfWeek');
      final rawStart = cell('startTime');
      final rawEnd = cell('endTime');
      final rawInstructor = cell('instructorName');
      final rawRoom = cell('room');
      final rawSession = cell('sessionType');
      final rawTerm = cell('academicTerm').trim().isEmpty
          ? defaultAcademicTerm
          : cell('academicTerm');
      final rawNotes = cell('notes');

      final errors = <String>[];
      if (rawCode.isEmpty || rawCode.length > 30) {
        errors.add('رمز المقرر مطلوب');
      }
      if (rawName.length < 2 || rawName.length > 150) {
        errors.add('اسم المقرر مطلوب (حرفان على الأقل)');
      }

      final matchedDept =
          AcademicLookupHelper.resolveDepartment(rawDept, departments);
      if (matchedDept == null) {
        errors.add('القسم «${rawDept.isEmpty ? "-" : rawDept}» غير معرف');
      } else {
        final authorized = actor.canManageDepartment(matchedDept.id) &&
            (authorizedDepartmentId.trim().isEmpty ||
                actor.isSystemAdmin ||
                matchedDept.id == authorizedDepartmentId);
        if (!authorized) {
          errors.add(
            'لا يُسمح باستيراد جدول لقسم غير مصرح لك بإدارته (${matchedDept.nameAr})',
          );
        }
      }

      final isSharedMajor = _isSharedToken(rawMajor);
      final matchedMajor = (matchedDept != null && !isSharedMajor)
          ? AcademicLookupHelper.resolveMajor(rawMajor, matchedDept.id, majors)
          : null;
      if (matchedDept != null && !isSharedMajor && matchedMajor == null) {
        errors.add('التخصص «$rawMajor» لا يتبع قسم ${matchedDept.nameAr}');
      }

      final isSharedGroup = _isSharedToken(rawGroup);
      final matchedGroup = (matchedDept != null && !isSharedGroup)
          ? AcademicLookupHelper.resolveStudyGroup(
              rawGroup,
              matchedDept.id,
              matchedMajor?.id ?? '',
              groups,
            )
          : null;
      if (matchedDept != null && !isSharedGroup && matchedGroup == null) {
        errors.add('المجموعة «$rawGroup» لا تتبع قسم ${matchedDept.nameAr}');
      }

      final parsedYear = AcademicLookupHelper.parseAcademicYear(rawYear);
      if (parsedYear == null) {
        errors.add(
          'السنة الدراسية «${rawYear.isEmpty ? "-" : rawYear}» غير صالحة',
        );
      }

      final parsedDay = parseWeekday(rawDay);
      if (parsedDay == null) {
        errors.add('اليوم «${rawDay.isEmpty ? "-" : rawDay}» غير صالح');
      }

      final startPair = normalizeTime24(rawStart);
      final endPair = normalizeTime24(rawEnd);
      if (startPair == null) {
        errors.add(
          'تنسيق وقت البداية «${rawStart.isEmpty ? "-" : rawStart}» غير صالح (استخدم HH:mm مثل 08:30)',
        );
      }
      if (endPair == null) {
        errors.add(
          'تنسيق وقت النهاية «${rawEnd.isEmpty ? "-" : rawEnd}» غير صالح (استخدم HH:mm مثل 10:00)',
        );
      }
      if (startPair != null &&
          endPair != null &&
          endPair.minutes <= startPair.minutes) {
        errors.add(
          'وقت النهاية (${endPair.formatted}) يجب أن يكون بعد وقت البداية (${startPair.formatted})',
        );
      }

      if (rawRoom.trim().isEmpty) {
        errors.add('اسم القاعة أو المختبر مطلوب');
      }

      final parsedSession = parseSessionType(rawSession);
      if (parsedSession == null) {
        errors.add(
          'نوع الجلسة «${rawSession.isEmpty ? "-" : rawSession}» غير صالح (محاضرة / مختبر / تطبيق)',
        );
      }

      if (errors.isNotEmpty ||
          matchedDept == null ||
          parsedYear == null ||
          parsedDay == null ||
          startPair == null ||
          endPair == null ||
          parsedSession == null) {
        draftRows.add(
          AnalyzedScheduleImportRow(
            rowNumber: row.rowNumber,
            rawCourseCode: rawCode,
            rawCourseName: rawName,
            rawDepartment: rawDept,
            rawMajor: rawMajor,
            rawGroup: rawGroup,
            rawAcademicYear: rawYear,
            rawDay: rawDay,
            rawStartTime: rawStart,
            rawEndTime: rawEnd,
            rawInstructor: rawInstructor,
            rawRoom: rawRoom,
            rawSessionType: rawSession,
            rawTerm: rawTerm,
            status: ScheduleImportRowStatus.error,
            errors: errors,
          ),
        );
        continue;
      }

      final resolvedGroupId = matchedGroup?.id ?? '';
      final resolvedMajorId = matchedMajor?.id ?? '';
      final sig =
          '${matchedDept.id}|$resolvedMajorId|$resolvedGroupId|${parsedYear.wireName}|${parsedDay.wireName}|${startPair.formatted}|${endPair.formatted}|$rawCode|${parsedSession.wireName}';
      final firstRow = seenSignatures[sig];
      if (firstRow != null) {
        draftRows.add(
          AnalyzedScheduleImportRow(
            rowNumber: row.rowNumber,
            rawCourseCode: rawCode,
            rawCourseName: rawName,
            rawDepartment: matchedDept.nameAr,
            rawMajor: matchedMajor?.nameAr ?? 'مقرر مشترك',
            rawGroup: matchedGroup?.nameAr ?? 'جميع المجموعات',
            rawAcademicYear: parsedYear.arabicLabel,
            rawDay: parsedDay.arabicLabel,
            rawStartTime: startPair.formatted,
            rawEndTime: endPair.formatted,
            rawInstructor: rawInstructor,
            rawRoom: rawRoom,
            rawSessionType: parsedSession.arabicLabel,
            rawTerm: rawTerm,
            status: ScheduleImportRowStatus.duplicateInFile,
            errors: ['صف مكرر داخل الملف (مطابق للصف $firstRow)'],
          ),
        );
        continue;
      }
      seenSignatures[sig] = row.rowNumber;

      final candidate = CourseScheduleEntry(
        id: '',
        collegeId: matchedDept.collegeId,
        departmentId: matchedDept.id,
        majorId: resolvedMajorId,
        groupId: resolvedGroupId,
        academicYear: parsedYear,
        dayOfWeek: parsedDay,
        startTime: startPair.formatted,
        endTime: endPair.formatted,
        courseCode: rawCode,
        courseName: rawName,
        instructorName: rawInstructor,
        room: rawRoom,
        sessionType: parsedSession,
        academicTerm: rawTerm,
        notes: rawNotes,
        active: true,
        createdByUid: actor.uid,
        updatedByUid: actor.uid,
        updatedAtMillis: DateTime.now().millisecondsSinceEpoch,
      );
      pendingEntries.add((rowNumber: row.rowNumber, entry: candidate));

      draftRows.add(
        AnalyzedScheduleImportRow(
          rowNumber: row.rowNumber,
          rawCourseCode: rawCode,
          rawCourseName: rawName,
          rawDepartment: matchedDept.nameAr,
          rawMajor: matchedMajor?.nameAr ?? 'مقرر مشترك',
          rawGroup: matchedGroup?.nameAr ?? 'جميع المجموعات',
          rawAcademicYear: parsedYear.arabicLabel,
          rawDay: parsedDay.arabicLabel,
          rawStartTime: startPair.formatted,
          rawEndTime: endPair.formatted,
          rawInstructor: rawInstructor,
          rawRoom: rawRoom,
          rawSessionType: parsedSession.arabicLabel,
          rawTerm: rawTerm,
          resolvedEntry: candidate,
          status: ScheduleImportRowStatus.newEntry,
        ),
      );
    }

    final finalRows = draftRows.map((item) {
      final candidate = item.resolvedEntry;
      if (candidate == null) return item;

      CourseScheduleEntry? existingMatch;
      for (final ex in existingSchedules) {
        if (ex.active &&
            ex.departmentId == candidate.departmentId &&
            ex.courseCode.toLowerCase() == candidate.courseCode.toLowerCase() &&
            ex.sessionType == candidate.sessionType &&
            ex.academicYear == candidate.academicYear &&
            ex.majorId == candidate.majorId &&
            ex.groupId == candidate.groupId &&
            ex.dayOfWeek == candidate.dayOfWeek) {
          existingMatch = ex;
          break;
        }
      }

      final conflicts = _detectConflicts(
        rowNumber: item.rowNumber,
        candidate: candidate,
        ignoreExistingId: existingMatch?.id,
        existingSchedules: existingSchedules,
        pendingEntries: pendingEntries,
      );

      if (conflicts.isNotEmpty) {
        return item.copyWith(
          matchedExistingId: existingMatch?.id,
          status: ScheduleImportRowStatus.conflict,
          conflicts: conflicts,
          resolvedEntry: existingMatch != null
              ? candidate.copyWith(id: existingMatch.id)
              : candidate,
        );
      }

      if (existingMatch == null) {
        return item.copyWith(
          status: ScheduleImportRowStatus.newEntry,
          diffSummary:
              'إضافة حصة جديدة (${candidate.dayOfWeek.arabicLabel} ${candidate.startTime}-${candidate.endTime})',
        );
      }

      final changes = <String>[
        if (existingMatch.courseName != candidate.courseName) 'الاسم',
        if (existingMatch.startTime != candidate.startTime ||
            existingMatch.endTime != candidate.endTime)
          'الوقت',
        if (existingMatch.room != candidate.room)
          'القاعة: ${existingMatch.room} -> ${candidate.room}',
        if (existingMatch.instructorName != candidate.instructorName) 'المدرس',
        if (existingMatch.academicTerm != candidate.academicTerm) 'الفصل',
      ];
      if (changes.isEmpty) {
        return item.copyWith(
          matchedExistingId: existingMatch.id,
          resolvedEntry: candidate.copyWith(id: existingMatch.id),
          status: ScheduleImportRowStatus.unchanged,
          diffSummary: 'مطابقة للجدول المنشور حاليًا',
        );
      }
      return item.copyWith(
        matchedExistingId: existingMatch.id,
        resolvedEntry: candidate.copyWith(id: existingMatch.id),
        status: ScheduleImportRowStatus.updateProposed,
        diffSummary: 'تحديث: ${changes.join("، ")}',
      );
    }).toList();

    return ScheduleImportAnalysis(
      fileName: spreadsheet.fileName,
      formatLabel: spreadsheet.formatLabel,
      sheetName: spreadsheet.sheetName,
      targetDepartmentId: authorizedDepartmentId,
      rows: finalRows,
    );
  }

  static List<ScheduleConflictWarning> _detectConflicts({
    required int rowNumber,
    required CourseScheduleEntry candidate,
    required String? ignoreExistingId,
    required List<CourseScheduleEntry> existingSchedules,
    required List<({int rowNumber, CourseScheduleEntry entry})> pendingEntries,
  }) {
    final cStart = normalizeTime24(candidate.startTime)?.minutes;
    final cEnd = normalizeTime24(candidate.endTime)?.minutes;
    if (cStart == null || cEnd == null) return const [];

    final warnings = <ScheduleConflictWarning>[];
    final seenKeys = <String>{};

    void addWarning(String typeLabel, String message) {
      if (seenKeys.add('$typeLabel$message')) {
        warnings.add(
          ScheduleConflictWarning(typeLabel: typeLabel, message: message),
        );
      }
    }

    void checkAgainst(CourseScheduleEntry other, String sourceLabel) {
      if (other.dayOfWeek != candidate.dayOfWeek) return;
      final oStart = normalizeTime24(other.startTime)?.minutes;
      final oEnd = normalizeTime24(other.endTime)?.minutes;
      if (oStart == null || oEnd == null) return;
      if (!(cStart < oEnd && cEnd > oStart)) return;

      if (candidate.room.trim().isNotEmpty &&
          candidate.room.toLowerCase() == other.room.toLowerCase()) {
        addWarning(
          'تعارض قاعة',
          'القاعة «${candidate.room}» مشغولة مع ${other.courseCode} (${other.startTime}-${other.endTime}) ($sourceLabel)',
        );
      }

      if (candidate.instructorName.trim().isNotEmpty &&
          other.instructorName.trim().isNotEmpty &&
          candidate.instructorName.toLowerCase() ==
              other.instructorName.toLowerCase()) {
        addWarning(
          'تعارض مدرس',
          'المدرس «${candidate.instructorName}» لديه ${other.courseCode} في نفس التوقيت ($sourceLabel)',
        );
      }

      final sameYear = candidate.academicYear == AcademicYear.all ||
          other.academicYear == AcademicYear.all ||
          candidate.academicYear == other.academicYear;
      final sameMajor = candidate.majorId.trim().isEmpty ||
          other.majorId.trim().isEmpty ||
          candidate.majorId == other.majorId;
      final sameGroup = candidate.groupId.trim().isEmpty ||
          other.groupId.trim().isEmpty ||
          candidate.groupId == other.groupId;
      if (candidate.departmentId == other.departmentId &&
          sameYear &&
          sameMajor &&
          sameGroup) {
        addWarning(
          'تعارض مجموعة',
          'المجموعة المستهدفة لديها حصة متزامنة (${other.courseCode} ${other.startTime}-${other.endTime}) ($sourceLabel)',
        );
      }
    }

    for (final existing in existingSchedules) {
      if (existing.active && existing.id != ignoreExistingId) {
        checkAgainst(existing, 'الجدول الحالي');
      }
    }
    for (final pending in pendingEntries) {
      if (pending.rowNumber != rowNumber) {
        checkAgainst(pending.entry, 'صف ${pending.rowNumber} في الملف');
      }
    }
    return warnings;
  }

  static Map<String, int> _mapHeaders(List<String> headers) {
    final result = <String, int>{};
    for (var idx = 0; idx < headers.length; idx++) {
      final key = AcademicLookupHelper.normalizeHeaderToken(headers[idx]);
      String? field;
      if (const {
        'رمز المقرر',
        'كود المقرر',
        'رمز_المقرر',
        'course_code',
        'coursecode',
        'code',
      }.contains(key)) {
        field = 'courseCode';
      } else if (const {
        'اسم المقرر',
        'المقرر',
        'اسم المادة',
        'course_name',
        'coursename',
        'subject',
      }.contains(key)) {
        field = 'courseName';
      } else if (const {
        'القسم',
        'القسم العلمي',
        'department',
        'department_id',
        'dept',
      }.contains(key)) {
        field = 'department';
      } else if (const {
        'التخصص',
        'البرنامج',
        'التخصص / مشترك',
        'major',
        'major_id',
        'program',
      }.contains(key)) {
        field = 'major';
      } else if (const {
        'المجموعة',
        'الشعبة',
        'group',
        'group_id',
        'study_group',
        'section',
      }.contains(key)) {
        field = 'group';
      } else if (const {
        'السنة الدراسية',
        'السنة',
        'المستوى',
        'academic_year',
        'academicyear',
        'year',
        'level',
      }.contains(key)) {
        field = 'academicYear';
      } else if (const {
        'اليوم',
        'يوم الاسبوع',
        'day',
        'day_of_week',
        'dayofweek',
        'weekday',
      }.contains(key)) {
        field = 'dayOfWeek';
      } else if (const {
        'وقت البداية',
        'من',
        'البداية',
        'start_time',
        'starttime',
        'start',
      }.contains(key)) {
        field = 'startTime';
      } else if (const {
        'وقت النهاية',
        'الى',
        'النهاية',
        'end_time',
        'endtime',
        'end',
      }.contains(key)) {
        field = 'endTime';
      } else if (const {
        'اسم المدرس',
        'المدرس',
        'المحاضر',
        'استاذ المقرر',
        'instructor',
        'instructor_name',
        'lecturer',
      }.contains(key)) {
        field = 'instructorName';
      } else if (const {
        'القاعة',
        'القاعة او المختبر',
        'المختبر',
        'المعمل',
        'room',
        'classroom',
        'lab',
      }.contains(key)) {
        field = 'room';
      } else if (const {
        'نوع الجلسة',
        'نوع الحصة',
        'النوع',
        'session_type',
        'sessiontype',
        'type',
      }.contains(key)) {
        field = 'sessionType';
      } else if (const {
        'الفصل الدراسي',
        'الفصل',
        'الفترة الاكاديمية',
        'academic_term',
        'term',
        'semester',
      }.contains(key)) {
        field = 'academicTerm';
      } else if (const {'ملاحظات', 'notes', 'note'}.contains(key)) {
        field = 'notes';
      }
      if (field != null) {
        result.putIfAbsent(field, () => idx);
      }
    }
    return result;
  }

  static bool _isSharedToken(String raw) {
    final clean = ImportSecurityHasher.normalizeDigits(raw)
        .trim()
        .toLowerCase()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا');
    return clean.isEmpty ||
        const {'مشترك', 'عام', 'الكل', 'all', 'shared', 'common', '-'}
            .contains(clean);
  }

  static WeekdayArabic? parseWeekday(String raw) {
    final clean = raw
        .trim()
        .toLowerCase()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا');
    if (const {'السبت', 'سبت', 'saturday', 'sat'}.contains(clean)) {
      return WeekdayArabic.saturday;
    }
    if (const {'الاحد', 'احد', 'sunday', 'sun'}.contains(clean)) {
      return WeekdayArabic.sunday;
    }
    if (const {'الاثنين', 'اثنين', 'monday', 'mon'}.contains(clean)) {
      return WeekdayArabic.monday;
    }
    if (const {'الثلاثاء', 'ثلاثاء', 'tuesday', 'tue'}.contains(clean)) {
      return WeekdayArabic.tuesday;
    }
    if (const {'الاربعاء', 'اربعاء', 'wednesday', 'wed'}.contains(clean)) {
      return WeekdayArabic.wednesday;
    }
    if (const {'الخميس', 'خميس', 'thursday', 'thu'}.contains(clean)) {
      return WeekdayArabic.thursday;
    }
    return null;
  }

  static SessionType? parseSessionType(String raw) {
    final clean =
        raw.trim().toLowerCase().replaceAll('أ', 'ا').replaceAll('ة', 'ه');
    if (clean.isEmpty) return SessionType.lecture;
    if (const {'محاضره', 'نظري', 'lecture', 'lec'}.contains(clean)) {
      return SessionType.lecture;
    }
    if (const {
      'مختبر',
      'معمل',
      'معمل عملي',
      'عملي',
      'lab',
      'laboratory',
    }.contains(clean)) {
      return SessionType.lab;
    }
    if (const {
      'تطبيق',
      'تمارين',
      'تطبيقات',
      'سكشن',
      'tutorial',
      'tut',
      'section',
    }.contains(clean)) {
      return SessionType.tutorial;
    }
    return null;
  }

  static ({String formatted, int minutes})? normalizeTime24(String raw) {
    final norm =
        ImportSecurityHasher.normalizeDigits(raw).trim().toLowerCase();
    if (norm.isEmpty) return null;
    final isPm = norm.contains('pm') || norm.contains('مساء') || norm.contains('م');
    final isAm = norm.contains('am') || norm.contains('صباح') || norm.contains('ص');
    final stripped = norm.replaceAll(RegExp(r'[^0-9:]'), '');
    final parts = stripped.split(':');
    int? hourRaw;
    int? minuteRaw;
    if (parts.length == 1) {
      hourRaw = int.tryParse(parts[0]);
      minuteRaw = 0;
    } else if (parts.length == 2) {
      hourRaw = int.tryParse(parts[0]);
      final minPart = parts[1].length > 2 ? parts[1].substring(0, 2) : parts[1];
      minuteRaw = int.tryParse(minPart);
    } else {
      return null;
    }
    if (hourRaw == null || minuteRaw == null) return null;
    var hour = hourRaw;
    if (isPm && hour >= 1 && hour <= 11) hour += 12;
    if (isAm && hour == 12) hour = 0;
    if (hour < 0 || hour > 23 || minuteRaw < 0 || minuteRaw > 59) return null;
    final formatted =
        '${hour.toString().padLeft(2, "0")}:${minuteRaw.toString().padLeft(2, "0")}';
    return (formatted: formatted, minutes: hour * 60 + minuteRaw);
  }
}
