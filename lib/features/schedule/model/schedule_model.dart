import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/audit/audit_model.dart';
import '../../../core/catalog/catalog_model.dart';
import '../../../core/config/firestore_error_handler.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/batch_commit_models.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/notifications/notification_dispatcher.dart';
import '../../../core/roster/roster_model.dart';
import 'course_schedule_entry.dart';
import 'schedule_exception.dart';
import 'schedule_import_analyzer.dart';

@immutable
class ScheduleImportUiState {
  const ScheduleImportUiState({
    this.isParsing = false,
    this.isCommitting = false,
    this.analysis,
    this.estimatedAudienceCount = 0,
    this.parseError,
    this.commitResult,
  });

  final bool isParsing;
  final bool isCommitting;
  final ScheduleImportAnalysis? analysis;
  final int estimatedAudienceCount;
  final String? parseError;
  final SchedulePublishCommitResult? commitResult;

  ScheduleImportUiState copyWith({
    bool? isParsing,
    bool? isCommitting,
    ScheduleImportAnalysis? analysis,
    bool clearAnalysis = false,
    int? estimatedAudienceCount,
    String? parseError,
    bool clearParseError = false,
    SchedulePublishCommitResult? commitResult,
    bool clearCommitResult = false,
  }) =>
      ScheduleImportUiState(
        isParsing: isParsing ?? this.isParsing,
        isCommitting: isCommitting ?? this.isCommitting,
        analysis: clearAnalysis ? null : (analysis ?? this.analysis),
        estimatedAudienceCount:
            estimatedAudienceCount ?? this.estimatedAudienceCount,
        parseError: clearParseError ? null : (parseError ?? this.parseError),
        commitResult:
            clearCommitResult ? null : (commitResult ?? this.commitResult),
      );
}

/// Pure-Dart validation, authorization, and notification copy rules for makeup lectures
/// and temporary schedule exceptions. Ported verbatim from Kotlin `ScheduleExceptionPolicy`.
abstract final class ScheduleExceptionPolicy {
  static final RegExp _dateLabelRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp _onlineUrlRegex =
      RegExp(r'^https?://.{4,490}$', caseSensitive: false);

  static int? parseMinutes(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  static String _trunc(String raw, int maxLen) =>
      raw.length > maxLen ? raw.substring(0, maxLen) : raw;

  static ScheduleException validateAndBuildEntry({
    required UserProfile actor,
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
    ScheduleChangeStatus status = ScheduleChangeStatus.published,
    ScheduleDeliveryMode deliveryMode = ScheduleDeliveryMode.inPerson,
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
    bool requireReasonByPolicy = false,
    bool notifyAudience = true,
  }) {
    final cleanCourseCode = courseCode.trim().toUpperCase();
    if (!actor.canManageCourse(departmentId, cleanCourseCode)) {
      throw StateError(
        actor.isFacultyMember
            ? 'يمكن لعضو هيئة التدريس تسجيل المحاضرات التعويضية والتغييرات للمقررات المسندة إليه فقط (${actor.assignedCourseCodes.join("، ")}).'
            : 'ليست لديك صلاحية إدارة المحاضرات التعويضية والتغييرات المؤقتة لهذا القسم.',
      );
    }

    final cleanCourseName = courseName.trim();
    final cleanDateLabel = eventDateLabel.trim();
    final cleanReason = reason.trim();
    final cleanStart = newStartTime.trim();
    final cleanEnd = newEndTime.trim();
    final cleanUrl = onlineMeetingUrl.trim();
    final cleanRoom = deliveryMode == ScheduleDeliveryMode.online
        ? (newRoom.trim().isEmpty ? 'عن بُعد' : newRoom.trim())
        : newRoom.trim();
    final cleanInstructor = instructorName.trim();
    final cleanGroupId = groupId.trim();

    if (departmentId.trim().isEmpty) {
      throw ArgumentError('يرجى اختيار القسم الأكاديمي.');
    }
    if (cleanCourseCode.isEmpty || cleanCourseCode.length > 30) {
      throw ArgumentError(
        'يرجى إدخال رمز المقرر بشكل صحيح (بحد أقصى 30 حرفًا).',
      );
    }
    if (cleanCourseName.length < 2 || cleanCourseName.length > 150) {
      throw ArgumentError('يرجى إدخال اسم المقرر الدراسي (حرفان على الأقل).');
    }
    if (cleanInstructor.length < 2 || cleanInstructor.length > 120) {
      throw ArgumentError('يرجى إدخال اسم المدرّس (حرفان على الأقل).');
    }
    if (eventDateMillis <= 0 || !_dateLabelRegex.hasMatch(cleanDateLabel)) {
      throw ArgumentError('يرجى تحديد تاريخ صالح للحدث الأكاديمي.');
    }
    if (cleanReason.length > 500) {
      throw ArgumentError('سبب التغيير يجب ألا يتجاوز 500 حرف.');
    }
    if (requireReasonByPolicy && cleanReason.length < 5) {
      throw ArgumentError(
        'سياسة القسم تُلزم بكتابة سبب التغيير (5 أحرف على الأقل).',
      );
    }

    final requiresTime = changeType == ScheduleChangeType.makeupLecture ||
        changeType == ScheduleChangeType.timeChange;
    final requiresLocation = changeType == ScheduleChangeType.makeupLecture ||
        changeType == ScheduleChangeType.roomChange;

    if (requiresTime) {
      final startMin = parseMinutes(cleanStart);
      final endMin = parseMinutes(cleanEnd);
      if (startMin == null || endMin == null || endMin <= startMin) {
        throw ArgumentError(
          'يرجى إدخال وقت البداية والنهاية بصيغة صحيحة (مثلاً 08:30 إلى 10:00).',
        );
      }
    } else if (cleanStart.isNotEmpty && cleanEnd.isNotEmpty) {
      final startMin = parseMinutes(cleanStart);
      final endMin = parseMinutes(cleanEnd);
      if (startMin == null || endMin == null || endMin <= startMin) {
        throw ArgumentError('وقت النهاية يجب أن يكون بعد وقت البداية.');
      }
    }

    if (requiresLocation &&
        deliveryMode == ScheduleDeliveryMode.inPerson &&
        (cleanRoom.isEmpty || cleanRoom.length > 80)) {
      throw ArgumentError('يرجى تحديد القاعة أو المعمل البديل.');
    }
    if (requiresLocation && deliveryMode == ScheduleDeliveryMode.online) {
      if (!_onlineUrlRegex.hasMatch(cleanUrl)) {
        throw ArgumentError(
          'يرجى إدخال رابط محاضرة صحيح يبدأ بـ https:// أو http://.',
        );
      }
    } else if (cleanUrl.isNotEmpty && !_onlineUrlRegex.hasMatch(cleanUrl)) {
      throw ArgumentError(
        'رابط المحاضرة عن بُعد يجب أن يبدأ بـ https:// أو http://.',
      );
    }

    final audienceKey = AcademicPost.buildAudienceKey(
      departmentId: departmentId,
      majorId: majorId,
      academicYear: academicYear,
      groupId: cleanGroupId,
    );

    return ScheduleException(
      id: existingId ?? '',
      collegeId: collegeId.trim().isEmpty ? 'col_eng' : collegeId.trim(),
      departmentId: departmentId,
      majorId: majorId,
      groupId: cleanGroupId,
      academicYear: academicYear,
      audienceKey: audienceKey,
      linkedScheduleId: linkedScheduleId.trim(),
      courseCode: cleanCourseCode,
      courseName: cleanCourseName,
      instructorName: cleanInstructor,
      changeType: changeType,
      status: status,
      deliveryMode: deliveryMode,
      onlineMeetingUrl:
          deliveryMode == ScheduleDeliveryMode.online ? cleanUrl : '',
      makeupRelation: makeupRelation,
      eventDateMillis: eventDateMillis,
      eventDateLabel: cleanDateLabel,
      dayOfWeek: dayOfWeek,
      originalTimeRange: _trunc(originalTimeRange.trim(), 60),
      originalRoom: _trunc(originalRoom.trim(), 80),
      newStartTime: _trunc(cleanStart, 20),
      newEndTime: _trunc(cleanEnd, 20),
      newRoom: _trunc(cleanRoom, 80),
      sessionType: sessionType,
      reason: cleanReason,
      notifyAudience: notifyAudience,
      createdByUid: actor.uid,
      createdByName: actor.displayName,
      updatedByUid: actor.uid,
      updatedAtMillis: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static String buildNotificationTitle({
    required ScheduleChangeType changeType,
    required String courseName,
    required bool isNew,
  }) {
    final prefix =
        isNew ? changeType.arabicLabel : 'تحديث ${changeType.arabicLabel}';
    return '$prefix: $courseName';
  }

  static String buildNotificationBody({
    required ScheduleChangeType changeType,
    required String courseCode,
    required String dayLabel,
    required String dateLabel,
    required String startTime,
    required String endTime,
    required String room,
    required ScheduleDeliveryMode deliveryMode,
    required MakeupRelationType makeupRelation,
    required String reason,
  }) {
    final details = <String>[
      '$courseCode • $dayLabel ($dateLabel)',
      if (changeType == ScheduleChangeType.makeupLecture)
        makeupRelation.arabicLabel,
      if (changeType != ScheduleChangeType.cancellation &&
          startTime.isNotEmpty &&
          endTime.isNotEmpty)
        'الوقت: $startTime - $endTime',
      if (changeType != ScheduleChangeType.cancellation) ...[
        if (deliveryMode == ScheduleDeliveryMode.online)
          'عن بُعد (رابط المحاضرة مرفق)'
        else if (room.isNotEmpty)
          'القاعة: $room',
      ],
      if (reason.isNotEmpty) reason,
    ];
    return details.join(' • ');
  }
}

abstract final class ScheduleDtos {
  static CourseScheduleEntry scheduleFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];
    return CourseScheduleEntry(
      id: doc.id,
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      majorId: (data['majorId'] as String?) ?? '',
      groupId: (data['groupId'] as String?) ?? '',
      academicYear: AcademicYear.fromRaw(data['academicYear'] as String?),
      dayOfWeek: WeekdayArabic.fromRaw(data['dayOfWeek'] as String?),
      startTime: (data['startTime'] as String?) ?? '',
      endTime: (data['endTime'] as String?) ?? '',
      courseCode: (data['courseCode'] as String?) ?? '',
      courseName: (data['courseName'] as String?) ?? '',
      instructorName: (data['instructorName'] as String?) ?? '',
      room: (data['room'] as String?) ?? '',
      sessionType: SessionType.fromRaw(data['sessionType'] as String?),
      academicTerm: (data['academicTerm'] as String?) ?? 'الفصل الحالي',
      notes: (data['notes'] as String?) ?? '',
      active: (data['active'] as bool?) ?? true,
      importBatchId: (data['importBatchId'] as String?) ?? '',
      createdByUid: (data['createdByUid'] as String?) ?? '',
      updatedByUid: (data['updatedByUid'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
      updatedAtMillis:
          updatedAt is Timestamp ? updatedAt.millisecondsSinceEpoch : 0,
    );
  }

  static Map<String, dynamic> scheduleToCreateMap(CourseScheduleEntry entry) =>
      {
        'collegeId': entry.collegeId,
        'departmentId': entry.departmentId,
        'majorId': entry.majorId,
        'groupId': entry.groupId,
        'academicYear': entry.academicYear.wireName,
        'dayOfWeek': entry.dayOfWeek.wireName,
        'startTime': entry.startTime,
        'endTime': entry.endTime,
        'courseCode': entry.courseCode,
        'courseName': entry.courseName,
        'instructorName': entry.instructorName,
        'room': entry.room,
        'sessionType': entry.sessionType.wireName,
        'academicTerm': entry.academicTerm,
        'importBatchId': entry.importBatchId,
        'notes': entry.notes,
        'active': entry.active,
        'createdByUid': entry.createdByUid,
        'updatedByUid': entry.updatedByUid.trim().isEmpty
            ? entry.createdByUid
            : entry.updatedByUid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Map<String, dynamic> scheduleToUpdateMap(CourseScheduleEntry entry) =>
      {
        'majorId': entry.majorId,
        'groupId': entry.groupId,
        'academicYear': entry.academicYear.wireName,
        'dayOfWeek': entry.dayOfWeek.wireName,
        'startTime': entry.startTime,
        'endTime': entry.endTime,
        'courseCode': entry.courseCode,
        'courseName': entry.courseName,
        'instructorName': entry.instructorName,
        'room': entry.room,
        'sessionType': entry.sessionType.wireName,
        'academicTerm': entry.academicTerm,
        'importBatchId': entry.importBatchId,
        'notes': entry.notes,
        'active': entry.active,
        'updatedByUid': entry.updatedByUid,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static ScheduleException exceptionFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];
    return ScheduleException(
      id: doc.id,
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      majorId: (data['majorId'] as String?) ?? '',
      groupId: (data['groupId'] as String?) ?? '',
      academicYear: AcademicYear.fromRaw(data['academicYear'] as String?),
      audienceKey: (data['audienceKey'] as String?) ?? '',
      linkedScheduleId: (data['linkedScheduleId'] as String?) ?? '',
      courseCode: (data['courseCode'] as String?) ?? '',
      courseName: (data['courseName'] as String?) ?? '',
      instructorName: (data['instructorName'] as String?) ?? '',
      changeType: ScheduleChangeType.fromRaw(data['changeType'] as String?),
      status: ScheduleChangeStatus.fromRaw(data['status'] as String?),
      deliveryMode:
          ScheduleDeliveryMode.fromRaw(data['deliveryMode'] as String?),
      onlineMeetingUrl: (data['onlineMeetingUrl'] as String?) ?? '',
      makeupRelation:
          MakeupRelationType.fromRaw(data['makeupRelation'] as String?),
      eventDateMillis: (data['eventDateMillis'] as num?)?.toInt() ?? 0,
      eventDateLabel: (data['eventDateLabel'] as String?) ?? '',
      dayOfWeek: WeekdayArabic.fromRaw(data['dayOfWeek'] as String?),
      originalTimeRange: (data['originalTimeRange'] as String?) ?? '',
      originalRoom: (data['originalRoom'] as String?) ?? '',
      newStartTime: (data['newStartTime'] as String?) ?? '',
      newEndTime: (data['newEndTime'] as String?) ?? '',
      newRoom: (data['newRoom'] as String?) ?? '',
      sessionType: SessionType.fromRaw(data['sessionType'] as String?),
      reason: (data['reason'] as String?) ?? '',
      notifyAudience: (data['notifyAudience'] as bool?) ?? true,
      createdByUid: (data['createdByUid'] as String?) ?? '',
      createdByName: (data['createdByName'] as String?) ?? '',
      updatedByUid: (data['updatedByUid'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
      updatedAtMillis:
          updatedAt is Timestamp ? updatedAt.millisecondsSinceEpoch : 0,
    );
  }

  static Map<String, dynamic> exceptionToCreateMap(ScheduleException entry) => {
        'collegeId': entry.collegeId,
        'departmentId': entry.departmentId,
        'majorId': entry.majorId,
        'groupId': entry.groupId,
        'academicYear': entry.academicYear.wireName,
        'audienceKey': entry.audienceKey,
        'linkedScheduleId': entry.linkedScheduleId,
        'courseCode': entry.courseCode,
        'courseName': entry.courseName,
        'instructorName': entry.instructorName,
        'changeType': entry.changeType.wireName,
        'status': entry.status.wireName,
        'deliveryMode': entry.deliveryMode.wireName,
        'onlineMeetingUrl': entry.onlineMeetingUrl,
        'makeupRelation': entry.makeupRelation.wireName,
        'eventDateMillis': entry.eventDateMillis,
        'eventDateLabel': entry.eventDateLabel,
        'dayOfWeek': entry.dayOfWeek.wireName,
        'originalTimeRange': entry.originalTimeRange,
        'originalRoom': entry.originalRoom,
        'newStartTime': entry.newStartTime,
        'newEndTime': entry.newEndTime,
        'newRoom': entry.newRoom,
        'sessionType': entry.sessionType.wireName,
        'reason': entry.reason,
        'notifyAudience': entry.notifyAudience,
        'createdByUid': entry.createdByUid,
        'createdByName': entry.createdByName,
        'updatedByUid': entry.updatedByUid.trim().isEmpty
            ? entry.createdByUid
            : entry.updatedByUid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Map<String, dynamic> exceptionToUpdateMap(ScheduleException entry) => {
        'majorId': entry.majorId,
        'groupId': entry.groupId,
        'academicYear': entry.academicYear.wireName,
        'audienceKey': entry.audienceKey,
        'linkedScheduleId': entry.linkedScheduleId,
        'courseCode': entry.courseCode,
        'courseName': entry.courseName,
        'instructorName': entry.instructorName,
        'changeType': entry.changeType.wireName,
        'status': entry.status.wireName,
        'deliveryMode': entry.deliveryMode.wireName,
        'onlineMeetingUrl': entry.onlineMeetingUrl,
        'makeupRelation': entry.makeupRelation.wireName,
        'eventDateMillis': entry.eventDateMillis,
        'eventDateLabel': entry.eventDateLabel,
        'dayOfWeek': entry.dayOfWeek.wireName,
        'originalTimeRange': entry.originalTimeRange,
        'originalRoom': entry.originalRoom,
        'newStartTime': entry.newStartTime,
        'newEndTime': entry.newEndTime,
        'newRoom': entry.newRoom,
        'sessionType': entry.sessionType.wireName,
        'reason': entry.reason,
        'notifyAudience': entry.notifyAudience,
        'updatedByUid': entry.updatedByUid,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

abstract interface class ScheduleModel {
  Stream<List<CourseScheduleEntry>> observeStudentSchedule(UserProfile profile);
  Stream<List<CourseScheduleEntry>> observeDepartmentSchedule(
    String departmentId, {
    bool includeInactive = false,
  });
  Stream<List<CourseScheduleEntry>> observeAllSchedules();

  Stream<List<ScheduleException>> observeStudentScheduleExceptions(
    UserProfile profile,
  );
  Stream<List<ScheduleException>> observeDepartmentScheduleExceptions(
    String departmentId, {
    bool includeClosed = true,
  });
  Stream<List<ScheduleException>> observeAllScheduleExceptions();

  Future<String> saveScheduleEntryWithPolicy({
    required UserProfile actor,
    required CourseScheduleEntry entry,
    required bool isNew,
  });

  Future<void> deleteScheduleEntryWithPolicy({
    required UserProfile actor,
    required CourseScheduleEntry entry,
  });

  Future<String> saveScheduleExceptionWithPolicy({
    required UserProfile actor,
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
    ScheduleChangeStatus status = ScheduleChangeStatus.published,
    ScheduleDeliveryMode deliveryMode = ScheduleDeliveryMode.inPerson,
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
    bool requireReasonByPolicy = false,
    bool notifyAudience = true,
  });

  Future<void> updateScheduleExceptionStatusWithPolicy({
    required UserProfile actor,
    required ScheduleException exception,
    required ScheduleChangeStatus newStatus,
    bool notifyAudience = false,
  });

  Future<SchedulePublishCommitResult> commitScheduleImportWithNotification({
    required UserProfile actor,
    required String authorizedDepartmentId,
    required String collegeId,
    required ScheduleImportAnalysis preview,
    required bool sendNotification,
    required String customNotificationTitle,
    required String customNotificationBody,
    required List<UserProfile> approvedDepartmentUsers,
    required List<StudentRosterEntry> departmentRoster,
  });

  Future<void> updateDepartmentReasonPolicy({
    required UserProfile actor,
    required String departmentId,
    required bool requireReason,
  });

  Future<void> seedInitialScheduleIfEmpty({
    required String creatorUid,
    String? departmentId,
  });
}

class FirestoreScheduleModel implements ScheduleModel {
  FirestoreScheduleModel({
    required this.db,
    required this.auditModel,
    required this.notificationDispatcher,
    required this.rosterModel,
    required this.catalogModel,
    required this.publishScheduleAnnouncement,
    FirebaseAuth? auth,
  }) : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final AuditModel auditModel;
  final NotificationDispatcher notificationDispatcher;
  final RosterModel rosterModel;
  final CatalogModel catalogModel;
  final Future<String> Function(UserProfile actor, AcademicPost post)
      publishScheduleAnnouncement;
  final FirebaseAuth auth;

  static String _trunc(String raw, int maxLen) =>
      raw.length > maxLen ? raw.substring(0, maxLen) : raw;

  String _requireUserId() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError(
        'User must be signed in with Google before accessing Firestore.',
      );
    }
    return uid;
  }

  static int _statusRank(ScheduleChangeStatus status) => switch (status) {
        ScheduleChangeStatus.published => 0,
        ScheduleChangeStatus.draft => 1,
        ScheduleChangeStatus.completed => 2,
        ScheduleChangeStatus.cancelled => 3,
      };

  static int _compareEntries(CourseScheduleEntry a, CourseScheduleEntry b) {
    final d = a.dayOfWeek.sortOrder.compareTo(b.dayOfWeek.sortOrder);
    if (d != 0) return d;
    final t = a.startTime.compareTo(b.startTime);
    if (t != 0) return t;
    return a.courseCode.compareTo(b.courseCode);
  }

  @override
  Stream<List<CourseScheduleEntry>> observeStudentSchedule(
    UserProfile profile,
  ) {
    final uid = auth.currentUser?.uid;
    if (uid == null ||
        uid.isEmpty ||
        !profile.isApproved ||
        profile.departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }
    final base = db
        .collection('course_schedules')
        .where('departmentId', isEqualTo: profile.departmentId)
        .where('active', isEqualTo: true);
    final query = profile.groupId.trim().isNotEmpty
        ? base.where('groupId', whereIn: ['', profile.groupId])
        : base.where('groupId', isEqualTo: '');

    return query.snapshots().map((snap) {
      return snap.docs.map(ScheduleDtos.scheduleFromDoc).toList()
        ..sort(_compareEntries);
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'course_schedules',
            auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<CourseScheduleEntry>> observeDepartmentSchedule(
    String departmentId, {
    bool includeInactive = false,
  }) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }
    final base = db
        .collection('course_schedules')
        .where('departmentId', isEqualTo: departmentId);
    final query =
        includeInactive ? base : base.where('active', isEqualTo: true);

    return query.snapshots().map((snap) {
      return snap.docs.map(ScheduleDtos.scheduleFromDoc).toList()
        ..sort(_compareEntries);
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'course_schedules',
            auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<CourseScheduleEntry>> observeAllSchedules() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection('course_schedules')
        .where('active', isEqualTo: true)
        .snapshots()
        .map((snap) {
      return snap.docs.map(ScheduleDtos.scheduleFromDoc).toList()
        ..sort(_compareEntries);
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'course_schedules',
            auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<ScheduleException>> observeStudentScheduleExceptions(
    UserProfile profile,
  ) {
    final uid = auth.currentUser?.uid;
    final keys = profile.studentAudienceKeys().take(10).toList();
    if (uid == null ||
        uid.isEmpty ||
        !profile.isApproved ||
        profile.departmentId.trim().isEmpty ||
        keys.isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection('schedule_exceptions')
        .where('departmentId', isEqualTo: profile.departmentId)
        .where('status', isEqualTo: ScheduleChangeStatus.published.wireName)
        .where('audienceKey', whereIn: keys)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(ScheduleDtos.exceptionFromDoc).toList()
        ..sort((a, b) {
          final d = a.eventDateMillis.compareTo(b.eventDateMillis);
          if (d != 0) return d;
          final t = a.newStartTime.compareTo(b.newStartTime);
          if (t != 0) return t;
          return a.courseCode.compareTo(b.courseCode);
        });
      return list;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'schedule_exceptions',
            auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<ScheduleException>> observeDepartmentScheduleExceptions(
    String departmentId, {
    bool includeClosed = true,
  }) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }
    final base = db
        .collection('schedule_exceptions')
        .where('departmentId', isEqualTo: departmentId);
    final query = includeClosed
        ? base
        : base.where('status',
            isEqualTo: ScheduleChangeStatus.published.wireName);

    return query.snapshots().map((snap) {
      final list = snap.docs.map(ScheduleDtos.exceptionFromDoc).toList()
        ..sort((a, b) {
          final s = _statusRank(a.status).compareTo(_statusRank(b.status));
          if (s != 0) return s;
          final d = a.eventDateMillis.compareTo(b.eventDateMillis);
          if (d != 0) return d;
          return b.updatedAtMillis.compareTo(a.updatedAtMillis);
        });
      return list;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'schedule_exceptions',
            auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<ScheduleException>> observeAllScheduleExceptions() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.value(const []);
    }
    return db.collection('schedule_exceptions').snapshots().map((snap) {
      final list = snap.docs.map(ScheduleDtos.exceptionFromDoc).toList()
        ..sort((a, b) {
          final s = _statusRank(a.status).compareTo(_statusRank(b.status));
          if (s != 0) return s;
          final d = a.eventDateMillis.compareTo(b.eventDateMillis);
          if (d != 0) return d;
          return b.updatedAtMillis.compareTo(a.updatedAtMillis);
        });
      return list;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'schedule_exceptions',
            auth: auth);
      }
      throw error;
    });
  }

  @override
  Future<String> saveScheduleEntryWithPolicy({
    required UserProfile actor,
    required CourseScheduleEntry entry,
    required bool isNew,
  }) async {
    if (!actor.canManageDepartmentContentIn(entry.departmentId)) {
      throw StateError('ليست لديك صلاحية إدارة جدول محاضرات هذا القسم.');
    }
    if (entry.courseCode.trim().isEmpty || entry.courseName.trim().length < 2) {
      throw ArgumentError('يرجى إدخال رمز واسم المقرر الدراسي.');
    }
    final startMin = ScheduleExceptionPolicy.parseMinutes(entry.startTime);
    final endMin = ScheduleExceptionPolicy.parseMinutes(entry.endTime);
    if (startMin == null || endMin == null || endMin <= startMin) {
      throw ArgumentError(
        'يرجى إدخال وقت البداية والنهاية بصيغة صحيحة (مثلاً 08:30 إلى 10:00).',
      );
    }
    if (entry.room.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال القاعة أو المختبر.');
    }

    var docPath = 'course_schedules';
    try {
      final uid = _requireUserId();
      final prepared = entry.copyWith(
        courseCode: entry.courseCode.trim().toUpperCase(),
        courseName: entry.courseName.trim(),
        instructorName: entry.instructorName.trim(),
        room: entry.room.trim(),
        notes: entry.notes.trim(),
        createdByUid:
            isNew ? uid : (entry.createdByUid.trim().isEmpty ? uid : entry.createdByUid),
        updatedByUid: uid,
      );
      final docRef = (isNew || prepared.id.trim().isEmpty)
          ? db.collection('course_schedules').doc()
          : db.collection('course_schedules').doc(prepared.id);
      docPath = docRef.path;
      if (isNew || prepared.id.trim().isEmpty) {
        await docRef.set(ScheduleDtos.scheduleToCreateMap(prepared));
      } else {
        await docRef.update(ScheduleDtos.scheduleToUpdateMap(prepared));
      }
      await auditModel.recordLog(
        action: isNew ? 'SCHEDULE_CREATED' : 'SCHEDULE_UPDATED',
        actorUid: uid,
        actorName: actor.displayName,
        departmentId: prepared.departmentId,
        targetType: 'SCHEDULE',
        targetId: docRef.id,
        summary:
            '${isNew ? "إضافة" : "تحديث"} حصة ${prepared.courseName} (${prepared.courseCode}) - ${prepared.dayOfWeek.arabicLabel}',
        scope: prepared.departmentId,
      );
      return docRef.id;
    } catch (e) {
      handleFirestoreError(
        e,
        isNew ? OperationType.create : OperationType.update,
        docPath,
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> deleteScheduleEntryWithPolicy({
    required UserProfile actor,
    required CourseScheduleEntry entry,
  }) async {
    if (!actor.canManageDepartmentContentIn(entry.departmentId)) {
      throw StateError('ليست لديك صلاحية أرشفة حصة من هذا القسم.');
    }
    if (entry.id.trim().isEmpty) {
      throw ArgumentError('معرّف الحصة غير صالح.');
    }
    final docPath = 'course_schedules/${entry.id}';
    try {
      final uid = _requireUserId();
      await db.collection('course_schedules').doc(entry.id).update({
        'active': false,
        'updatedByUid': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await auditModel.recordLog(
        action: 'SCHEDULE_ARCHIVED',
        actorUid: uid,
        actorName: actor.displayName,
        departmentId: entry.departmentId,
        targetType: 'SCHEDULE',
        targetId: entry.id,
        summary: 'أرشفة حصة ${entry.courseName} (${entry.courseCode})',
        scope: entry.departmentId,
      );
    } catch (e) {
      handleFirestoreError(e, OperationType.update, docPath, auth: auth);
      rethrow;
    }
  }

  @override
  Future<String> saveScheduleExceptionWithPolicy({
    required UserProfile actor,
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
    ScheduleChangeStatus status = ScheduleChangeStatus.published,
    ScheduleDeliveryMode deliveryMode = ScheduleDeliveryMode.inPerson,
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
    bool requireReasonByPolicy = false,
    bool notifyAudience = true,
  }) async {
    final validated = ScheduleExceptionPolicy.validateAndBuildEntry(
      actor: actor,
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
      requireReasonByPolicy: requireReasonByPolicy,
      notifyAudience: notifyAudience,
    );

    final isNew = existingId == null || existingId.trim().isEmpty;
    var docPath = 'schedule_exceptions';
    try {
      final uid = _requireUserId();
      final docRef = (isNew || validated.id.trim().isEmpty)
          ? db.collection('schedule_exceptions').doc()
          : db.collection('schedule_exceptions').doc(validated.id);
      docPath = docRef.path;
      if (isNew || validated.id.trim().isEmpty) {
        await docRef.set(ScheduleDtos.exceptionToCreateMap(validated));
      } else {
        await docRef.update(ScheduleDtos.exceptionToUpdateMap(validated));
      }
      final savedId = docRef.id;
      final actionLabel = isNew && status == ScheduleChangeStatus.draft
          ? 'SCHEDULE_EXCEPTION_DRAFT_CREATED'
          : (isNew ? 'SCHEDULE_EXCEPTION_CREATED' : 'SCHEDULE_EXCEPTION_UPDATED');

      await auditModel.recordLog(
        action: actionLabel,
        actorUid: uid,
        actorName: actor.displayName,
        departmentId: validated.departmentId,
        targetType: 'SCHEDULE_EXCEPTION',
        targetId: savedId,
        summary:
            '${isNew ? "تسجيل" : "تحديث"} ${changeType.arabicLabel} (${status.arabicLabel}): ${validated.courseName} (${validated.courseCode}) بتاريخ ${validated.eventDateLabel}',
        scope: validated.audienceKey,
      );

      if (notifyAudience && status == ScheduleChangeStatus.published) {
        final title = ScheduleExceptionPolicy.buildNotificationTitle(
          changeType: changeType,
          courseName: validated.courseName,
          isNew: isNew,
        );
        final body = ScheduleExceptionPolicy.buildNotificationBody(
          changeType: changeType,
          courseCode: validated.courseCode,
          dayLabel: dayOfWeek.arabicLabel,
          dateLabel: validated.eventDateLabel,
          startTime: validated.newStartTime,
          endTime: validated.newEndTime,
          room: validated.newRoom,
          deliveryMode: deliveryMode,
          makeupRelation: makeupRelation,
          reason: validated.reason,
        );
        await notificationDispatcher.createTargetedNotification(
          postId: savedId,
          title: _trunc(title, 180),
          body: _trunc(body, 400),
          category: PostCategory.schedule,
          departmentId: validated.departmentId,
          majorId: validated.majorId,
          groupId: validated.groupId,
          academicYear: validated.academicYear,
          createdByUid: uid,
          scope: AcademicPostScope.department,
        );
      }
      return savedId;
    } catch (e) {
      handleFirestoreError(
        e,
        isNew ? OperationType.create : OperationType.update,
        docPath,
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> updateScheduleExceptionStatusWithPolicy({
    required UserProfile actor,
    required ScheduleException exception,
    required ScheduleChangeStatus newStatus,
    bool notifyAudience = false,
  }) async {
    if (!actor.canManageCourse(exception.departmentId, exception.courseCode)) {
      throw StateError('ليست لديك صلاحية تعديل حالة هذا التغيير.');
    }
    if (exception.id.trim().isEmpty) {
      throw ArgumentError('معرّف التغيير غير صالح.');
    }
    final docPath = 'schedule_exceptions/${exception.id}';
    try {
      final uid = _requireUserId();
      await db.collection('schedule_exceptions').doc(exception.id).update({
        'status': newStatus.wireName,
        'updatedByUid': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final action = switch (newStatus) {
        ScheduleChangeStatus.draft => 'SCHEDULE_EXCEPTION_DRAFTED',
        ScheduleChangeStatus.published => 'SCHEDULE_EXCEPTION_PUBLISHED',
        ScheduleChangeStatus.cancelled => 'SCHEDULE_EXCEPTION_CANCELLED',
        ScheduleChangeStatus.completed => 'SCHEDULE_EXCEPTION_COMPLETED',
      };
      await auditModel.recordLog(
        action: action,
        actorUid: uid,
        actorName: actor.displayName,
        departmentId: exception.departmentId,
        targetType: 'SCHEDULE_EXCEPTION',
        targetId: exception.id,
        summary:
            'تغيير حالة ${exception.changeType.arabicLabel} لمقرر ${exception.courseName} إلى ${newStatus.arabicLabel}',
        scope: exception.audienceKey,
      );
      if (notifyAudience &&
          (newStatus == ScheduleChangeStatus.published ||
              newStatus == ScheduleChangeStatus.cancelled)) {
        final notifTitle = newStatus == ScheduleChangeStatus.published
            ? '${exception.changeType.arabicLabel}: ${exception.courseName}'
            : 'إلغاء ${exception.changeType.arabicLabel}: ${exception.courseName}';
        final notifBody = newStatus == ScheduleChangeStatus.published
            ? '${exception.courseCode} • ${exception.dayOfWeek.arabicLabel} (${exception.eventDateLabel}) • ${exception.newStartTime.trim().isEmpty ? exception.originalTimeRange : exception.newStartTime} • ${exception.newRoom.trim().isEmpty ? exception.originalRoom : exception.newRoom}'
            : 'تم إلغاء ${exception.changeType.arabicLabel} المقرر بتاريخ ${exception.eventDateLabel} (${exception.courseCode}).';
        await notificationDispatcher.createTargetedNotification(
          postId: exception.id,
          title: _trunc(notifTitle, 180),
          body: _trunc(notifBody, 400),
          category: PostCategory.schedule,
          departmentId: exception.departmentId,
          majorId: exception.majorId,
          groupId: exception.groupId,
          academicYear: exception.academicYear,
          createdByUid: uid,
          scope: AcademicPostScope.department,
        );
      }
    } catch (e) {
      handleFirestoreError(e, OperationType.update, docPath, auth: auth);
      rethrow;
    }
  }

  @override
  Future<SchedulePublishCommitResult> commitScheduleImportWithNotification({
    required UserProfile actor,
    required String authorizedDepartmentId,
    required String collegeId,
    required ScheduleImportAnalysis preview,
    required bool sendNotification,
    required String customNotificationTitle,
    required String customNotificationBody,
    required List<UserProfile> approvedDepartmentUsers,
    required List<StudentRosterEntry> departmentRoster,
  }) async {
    if (!actor.canManageDepartmentContentIn(authorizedDepartmentId)) {
      throw StateError('ليست لديك صلاحية استيراد أو نشر جدول هذا القسم.');
    }

    final creates = preview.rows
        .where((r) => r.status == ScheduleImportRowStatus.newEntry)
        .map((r) => r.resolvedEntry)
        .whereType<CourseScheduleEntry>()
        .toList();

    final updates = <CourseScheduleEntry>[];
    for (final row in preview.rows) {
      if (row.status != ScheduleImportRowStatus.updateProposed) continue;
      final resolved = row.resolvedEntry;
      final existingId = row.matchedExistingId ??
          (resolved != null && resolved.id.trim().isNotEmpty
              ? resolved.id
              : null);
      if (resolved != null && existingId != null) {
        updates.add(resolved.copyWith(id: existingId));
      }
    }

    if (creates.isEmpty && updates.isEmpty) {
      throw ArgumentError('لا توجد حصص صالحة وجديدة/معدلة للاعتماد.');
    }

    final rng = Random.secure().nextInt(0xFFFFFF).toRadixString(16);
    final batchId = 'imp_sch_${DateTime.now().millisecondsSinceEpoch}_$rng';
    final saveOutcome = await _saveScheduleEntriesBatch(
      creates: creates,
      updates: updates,
      actorUid: actor.uid,
      batchId: batchId,
    );

    final skippedCount = preview.rows
        .where((r) => r.status == ScheduleImportRowStatus.unchanged)
        .length;
    final preFailedCount = preview.rows
        .where(
          (r) =>
              r.status == ScheduleImportRowStatus.error ||
              r.status == ScheduleImportRowStatus.duplicateInFile ||
              r.status == ScheduleImportRowStatus.conflict,
        )
        .length;

    await rosterModel.recordScheduleImportBatch(
      ImportBatchRecord(
        id: batchId,
        importType: 'COURSE_SCHEDULE',
        departmentId: authorizedDepartmentId,
        fileName: preview.fileName,
        totalRows: preview.totalRows,
        createdCount: saveOutcome.createdCount,
        updatedCount: saveOutcome.updatedCount,
        skippedCount: skippedCount,
        failedCount: preFailedCount + saveOutcome.failedCount,
        partialFailureSummary:
            _trunc(saveOutcome.failedDetails.join(' | '), 600),
        uploadedByUid: actor.uid,
        uploadedByName: actor.displayName,
      ),
    );

    await auditModel.recordLog(
      action: 'SCHEDULE_IMPORT_COMMITTED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: authorizedDepartmentId,
      targetType: 'SCHEDULE',
      targetId: batchId,
      summary:
          'استيراد جدول (${preview.fileName}): إضافة ${saveOutcome.createdCount}، تحديث ${saveOutcome.updatedCount}، أخطاء ${preFailedCount + saveOutcome.failedCount}',
      outcome: saveOutcome.failedCount > 0 ? 'PARTIAL' : 'SUCCESS',
      scope: authorizedDepartmentId,
    );

    if (!sendNotification) {
      return SchedulePublishCommitResult(
        batchOutcome: saveOutcome,
        dispatchAttempted: false,
        dispatchSucceeded: false,
      );
    }

    final impacted = [...creates, ...updates];
    final distinctGroups = impacted.map((e) => e.groupId).toSet();
    final singleGroupId =
        distinctGroups.length == 1 ? distinctGroups.first : '';
    final distinctMajors = impacted.map((e) => e.majorId).toSet();
    final singleMajorId =
        distinctMajors.length == 1 ? distinctMajors.first : '';
    final distinctYears = impacted.map((e) => e.academicYear).toSet();
    final singleYear =
        distinctYears.length == 1 ? distinctYears.first : AcademicYear.all;

    final audienceKey = AcademicPost.buildAudienceKey(
      departmentId: authorizedDepartmentId,
      majorId: singleMajorId,
      academicYear: singleYear,
      groupId: singleGroupId,
    );

    final estimatedCount = AcademicPost.estimateTargetAudienceCount(
      departmentId: authorizedDepartmentId,
      majorId: singleMajorId,
      groupId: singleGroupId,
      academicYear: singleYear,
      approvedUsers: approvedDepartmentUsers,
      roster: departmentRoster,
    );

    final postTitle = customNotificationTitle.trim().isEmpty
        ? 'تحديث جدول المحاضرات'
        : customNotificationTitle.trim();
    final postBody = customNotificationBody.trim().isEmpty
        ? 'تم نشر ${saveOutcome.createdCount + saveOutcome.updatedCount} حصة في جدول القسم (${preview.fileName}). افتح تبويب الجدول لمراجعة المواعيد والقاعات.'
        : customNotificationBody.trim();

    String savedPostId;
    try {
      savedPostId = await publishScheduleAnnouncement(
        actor,
        AcademicPost(
          id: '',
          title: _trunc(postTitle, 180),
          content: _trunc(postBody, 4000),
          category: PostCategory.schedule,
          status: PostStatus.published,
          collegeId: collegeId,
          departmentId: authorizedDepartmentId,
          majorId: singleMajorId,
          groupId: singleGroupId,
          academicYear: singleYear,
          audienceKey: audienceKey,
          notifyAudience: true,
          createdByUid: actor.uid,
          createdByName: actor.displayName,
          updatedByUid: actor.uid,
          publishedAtMillis: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    } catch (err) {
      return SchedulePublishCommitResult(
        batchOutcome: saveOutcome,
        dispatchAttempted: true,
        dispatchSucceeded: false,
        dispatchErrorMessage:
            'تم حفظ الجدول بنجاح، لكن تعذر نشر إشعار التحديث: $err',
        targetedStudentCount: estimatedCount,
      );
    }

    try {
      final notificationId =
          await notificationDispatcher.createTargetedNotification(
        postId: savedPostId,
        title: _trunc(postTitle, 180),
        body: _trunc(postBody, 400),
        category: PostCategory.schedule,
        departmentId: authorizedDepartmentId,
        majorId: singleMajorId,
        groupId: singleGroupId,
        academicYear: singleYear,
        createdByUid: actor.uid,
        scope: AcademicPostScope.department,
      );
      await notificationDispatcher.recordNotificationDispatchLog(
        NotificationDispatchLog(
          id: '',
          notificationId: notificationId,
          postId: savedPostId,
          departmentId: authorizedDepartmentId,
          groupId: singleGroupId,
          audienceKey: audienceKey,
          targetedCount: estimatedCount,
          successCount: estimatedCount,
          failureCount: 0,
          summary:
              'تم إرسال تنبيه تحديث الجدول لجمهور ($audienceKey) بعدد متوقع $estimatedCount طالب',
          dispatchedByUid: actor.uid,
        ),
      );
      await auditModel.recordLog(
        action: 'SCHEDULE_NOTIFICATION_DISPATCHED',
        actorUid: actor.uid,
        actorName: actor.displayName,
        departmentId: authorizedDepartmentId,
        targetType: 'NOTIFICATION',
        targetId: notificationId,
        summary:
            'إشعار نشر جدول لجمهور $audienceKey ($estimatedCount طالب)',
        scope: audienceKey,
      );
      return SchedulePublishCommitResult(
        batchOutcome: saveOutcome,
        publishedAnnouncementId: savedPostId,
        dispatchAttempted: true,
        dispatchSucceeded: true,
        targetedStudentCount: estimatedCount,
      );
    } catch (err) {
      return SchedulePublishCommitResult(
        batchOutcome: saveOutcome,
        publishedAnnouncementId: savedPostId,
        dispatchAttempted: true,
        dispatchSucceeded: false,
        dispatchErrorMessage:
            'تم حفظ الجدول لكن فشل إرسال الإشعار: $err',
        targetedStudentCount: estimatedCount,
      );
    }
  }

  Future<BatchCommitOutcome> _saveScheduleEntriesBatch({
    required List<CourseScheduleEntry> creates,
    required List<CourseScheduleEntry> updates,
    required String actorUid,
    required String batchId,
  }) async {
    final uid = _requireUserId();
    if (uid != actorUid) {
      throw StateError('Actor UID mismatch.');
    }
    var createdCount = 0;
    var updatedCount = 0;
    var failedCount = 0;
    final failedDetails = <String>[];

    final ops = <({bool isCreate, CourseScheduleEntry entry})>[
      for (final e in creates) (isCreate: true, entry: e),
      for (final e in updates) (isCreate: false, entry: e),
    ];

    for (var i = 0; i < ops.length; i += 350) {
      final end = (i + 350) < ops.length ? (i + 350) : ops.length;
      final chunk = ops.sublist(i, end);
      final chunkIdx = (i ~/ 350) + 1;
      try {
        final batch = db.batch();
        for (final op in chunk) {
          final prepared = op.entry.copyWith(
            importBatchId: batchId,
            updatedByUid: uid,
          );
          if (op.isCreate || prepared.id.trim().isEmpty) {
            final ref = db.collection('course_schedules').doc();
            batch.set(
              ref,
              ScheduleDtos.scheduleToCreateMap(
                prepared.copyWith(createdByUid: uid),
              ),
            );
          } else {
            final ref = db.collection('course_schedules').doc(prepared.id);
            batch.update(ref, ScheduleDtos.scheduleToUpdateMap(prepared));
          }
        }
        await batch.commit();
        createdCount += chunk.where((o) => o.isCreate).length;
        updatedCount += chunk.where((o) => !o.isCreate).length;
      } catch (chunkErr) {
        failedCount += chunk.length;
        failedDetails.add('الحزمة $chunkIdx: $chunkErr');
      }
    }

    return BatchCommitOutcome(
      batchId: batchId,
      createdCount: createdCount,
      updatedCount: updatedCount,
      skippedCount: 0,
      failedCount: failedCount,
      failedDetails: failedDetails,
    );
  }

  @override
  Future<void> updateDepartmentReasonPolicy({
    required UserProfile actor,
    required String departmentId,
    required bool requireReason,
  }) async {
    if (!actor.canManageDepartment(departmentId)) {
      throw StateError('ليست لديك صلاحية تعديل سياسة هذا القسم.');
    }
    await catalogModel.updateDepartmentScheduleChangePolicy(
      departmentId,
      requireReason,
    );
    await auditModel.recordLog(
      action: 'DEPT_REASON_POLICY_UPDATED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: departmentId,
      targetType: 'DEPARTMENT',
      targetId: departmentId,
      summary: requireReason
          ? 'تفعيل إلزامية ذكر سبب تغيير المحاضرة'
          : 'جعل ذكر سبب تغيير المحاضرة اختياريًا',
      scope: departmentId,
    );
  }

  @override
  Future<void> seedInitialScheduleIfEmpty({
    required String creatorUid,
    String? departmentId,
  }) async {
    try {
      final scopedDept =
          (departmentId != null && departmentId.trim().isNotEmpty)
              ? departmentId.trim()
              : null;
      final query = scopedDept != null
          ? db
              .collection('course_schedules')
              .where('departmentId', isEqualTo: scopedDept)
              .limit(1)
          : db.collection('course_schedules').limit(1);
      final existing = await query.get();
      if (existing.docs.isNotEmpty) return;

      final uid = creatorUid.trim().isEmpty ? _requireUserId() : creatorUid;
      final all = DefaultScheduleSeed.entries(uid);
      final candidates = scopedDept != null
          ? all.where((e) => e.departmentId == scopedDept).toList()
          : all;
      if (candidates.isEmpty && scopedDept != null) {
        throw StateError(
          'لا توجد حصص نموذجية جاهزة لهذا القسم؛ استخدم زر «إضافة مقرر للجدول» لإدخال المقررات.',
        );
      }
      final batch = db.batch();
      for (final entry in candidates) {
        batch.set(
          db.collection('course_schedules').doc(entry.id),
          ScheduleDtos.scheduleToCreateMap(entry),
        );
      }
      await batch.commit();
    } catch (e) {
      handleFirestoreError(e, OperationType.write, 'course_schedules',
          auth: auth);
      rethrow;
    }
  }
}

abstract final class DefaultScheduleSeed {
  static List<CourseScheduleEntry> entries(String creatorUid) => [
        CourseScheduleEntry(
          id: 'sched_cs101_sat',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          academicYear: AcademicYear.year1,
          dayOfWeek: WeekdayArabic.saturday,
          startTime: '08:30',
          endTime: '10:00',
          courseCode: 'CS101',
          courseName: 'مقدمة في البرمجة المهيكلة',
          instructorName: 'د. خالد السالم',
          room: 'قاعة 101 - المبنى أ',
          sessionType: SessionType.lecture,
          notes: 'إحضار الكتاب المقرر للفصل الأول',
          createdByUid: creatorUid,
        ),
        CourseScheduleEntry(
          id: 'sched_cs102_sun',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          academicYear: AcademicYear.year1,
          dayOfWeek: WeekdayArabic.sunday,
          startTime: '10:15',
          endTime: '12:00',
          courseCode: 'CS102L',
          courseName: 'معمل البرمجة بلغة Dart',
          instructorName: 'م. ريم العتيبي',
          room: 'معمل الحاسوب 2',
          sessionType: SessionType.lab,
          notes: 'تطبيق عملي أسبوعي',
          createdByUid: creatorUid,
        ),
        CourseScheduleEntry(
          id: 'sched_cs201_sun',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: 'major_se',
          academicYear: AcademicYear.year2,
          dayOfWeek: WeekdayArabic.sunday,
          startTime: '08:30',
          endTime: '10:00',
          courseCode: 'CS201',
          courseName: 'هياكل البيانات والخوارزميات',
          instructorName: 'د. طارق المنصور',
          room: 'قاعة 204 - الهندسة',
          sessionType: SessionType.lecture,
          createdByUid: creatorUid,
        ),
        CourseScheduleEntry(
          id: 'sched_ai202_mon',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: 'major_ai',
          academicYear: AcademicYear.year2,
          dayOfWeek: WeekdayArabic.monday,
          startTime: '09:00',
          endTime: '10:30',
          courseCode: 'AI202',
          courseName: 'مبادئ الذكاء الاصطناعي',
          instructorName: 'د. سارة الحربي',
          room: 'مدرج الخوارزمي',
          sessionType: SessionType.lecture,
          notes: 'مراجعة نماذج البحث الذكي',
          createdByUid: creatorUid,
        ),
        CourseScheduleEntry(
          id: 'sched_ai202_lab_tue',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: 'major_ai',
          academicYear: AcademicYear.year2,
          dayOfWeek: WeekdayArabic.tuesday,
          startTime: '11:00',
          endTime: '12:30',
          courseCode: 'AI202L',
          courseName: 'تطبيقات تعلم الآلة العملي',
          instructorName: 'م. فيصل الدوسري',
          room: 'معمل الذكاء الاصطناعي',
          sessionType: SessionType.lab,
          createdByUid: creatorUid,
        ),
        CourseScheduleEntry(
          id: 'sched_se305_wed',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: 'major_se',
          academicYear: AcademicYear.year3,
          dayOfWeek: WeekdayArabic.wednesday,
          startTime: '08:30',
          endTime: '10:00',
          courseCode: 'SE305',
          courseName: 'معمارية البرمجيات وجودتها',
          instructorName: 'د. عمر الشريف',
          room: 'قاعة 305',
          sessionType: SessionType.lecture,
          notes: 'مناقشة مشاريع MVC والمعمارية النظيفة',
          createdByUid: creatorUid,
        ),
        CourseScheduleEntry(
          id: 'sched_cs410_thu',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          academicYear: AcademicYear.year4,
          dayOfWeek: WeekdayArabic.thursday,
          startTime: '10:30',
          endTime: '12:00',
          courseCode: 'CS410',
          courseName: 'ندوة مشاريع التخرج',
          instructorName: 'لجنة الإشراف الأكاديمي',
          room: 'قاعة الاجتماعات الكبرى',
          sessionType: SessionType.tutorial,
          notes: 'عرض التقدم الأسبوعي للفرق',
          createdByUid: creatorUid,
        ),
        CourseScheduleEntry(
          id: 'sched_is201_mon',
          collegeId: 'col_eng',
          departmentId: 'dept_is',
          majorId: 'major_bis',
          academicYear: AcademicYear.year2,
          dayOfWeek: WeekdayArabic.monday,
          startTime: '10:00',
          endTime: '11:30',
          courseCode: 'IS201',
          courseName: 'نظم إدارة قواعد البيانات',
          instructorName: 'د. نورة القحطاني',
          room: 'قاعة 112',
          sessionType: SessionType.lecture,
          createdByUid: creatorUid,
        ),
      ];
}
