import 'package:flutter/foundation.dart';

import 'academic_enums.dart';

@immutable
class StudentRosterEntry {
  const StudentRosterEntry({
    required this.studentNumber,
    required this.fullName,
    required this.collegeId,
    required this.departmentId,
    required this.majorId,
    required this.groupId,
    required this.academicYear,
    this.universityEmail = '',
    this.activationCodeSha256 = '',
    this.boundUid = '',
    this.verificationMethod = StudentVerificationMethod.none,
    this.importBatchId = '',
    this.active = true,
    this.updatedAtMillis = 0,
  });

  final String studentNumber;
  final String fullName;
  final String collegeId;
  final String departmentId;
  final String majorId;
  final String groupId;
  final AcademicYear academicYear;
  final String universityEmail;
  final String activationCodeSha256;
  final String boundUid;
  final StudentVerificationMethod verificationMethod;
  final String importBatchId;
  final bool active;
  final int updatedAtMillis;

  StudentRosterEntry copyWith({
    String? studentNumber,
    String? fullName,
    String? collegeId,
    String? departmentId,
    String? majorId,
    String? groupId,
    AcademicYear? academicYear,
    String? universityEmail,
    String? activationCodeSha256,
    String? boundUid,
    StudentVerificationMethod? verificationMethod,
    String? importBatchId,
    bool? active,
    int? updatedAtMillis,
  }) =>
      StudentRosterEntry(
        studentNumber: studentNumber ?? this.studentNumber,
        fullName: fullName ?? this.fullName,
        collegeId: collegeId ?? this.collegeId,
        departmentId: departmentId ?? this.departmentId,
        majorId: majorId ?? this.majorId,
        groupId: groupId ?? this.groupId,
        academicYear: academicYear ?? this.academicYear,
        universityEmail: universityEmail ?? this.universityEmail,
        activationCodeSha256: activationCodeSha256 ?? this.activationCodeSha256,
        boundUid: boundUid ?? this.boundUid,
        verificationMethod: verificationMethod ?? this.verificationMethod,
        importBatchId: importBatchId ?? this.importBatchId,
        active: active ?? this.active,
        updatedAtMillis: updatedAtMillis ?? this.updatedAtMillis,
      );
}

@immutable
class AffiliationChangeRequest {
  const AffiliationChangeRequest({
    required this.id,
    required this.uid,
    required this.studentName,
    required this.currentStudentNumber,
    required this.currentDepartmentId,
    required this.requestedStudentNumber,
    required this.requestedCollegeId,
    required this.requestedDepartmentId,
    required this.requestedMajorId,
    required this.requestedGroupId,
    required this.requestedAcademicYear,
    required this.reason,
    this.status = AffiliationRequestStatus.pending,
    this.reviewedByUid = '',
    this.reviewNote = '',
    this.createdAtMillis = 0,
    this.updatedAtMillis = 0,
  });

  final String id;
  final String uid;
  final String studentName;
  final String currentStudentNumber;
  final String currentDepartmentId;
  final String requestedStudentNumber;
  final String requestedCollegeId;
  final String requestedDepartmentId;
  final String requestedMajorId;
  final String requestedGroupId;
  final AcademicYear requestedAcademicYear;
  final String reason;
  final AffiliationRequestStatus status;
  final String reviewedByUid;
  final String reviewNote;
  final int createdAtMillis;
  final int updatedAtMillis;
}

@immutable
class ImportBatchRecord {
  const ImportBatchRecord({
    required this.id,
    required this.importType,
    required this.departmentId,
    required this.fileName,
    required this.totalRows,
    required this.createdCount,
    required this.updatedCount,
    required this.skippedCount,
    required this.failedCount,
    this.partialFailureSummary = '',
    required this.uploadedByUid,
    required this.uploadedByName,
    this.createdAtMillis = 0,
  });

  final String id;
  final String importType; // "STUDENT_ROSTER" | "COURSE_SCHEDULE"
  final String departmentId;
  final String fileName;
  final int totalRows;
  final int createdCount;
  final int updatedCount;
  final int skippedCount;
  final int failedCount;
  final String partialFailureSummary;
  final String uploadedByUid;
  final String uploadedByName;
  final int createdAtMillis;
}

@immutable
class NotificationDispatchLog {
  const NotificationDispatchLog({
    required this.id,
    required this.notificationId,
    required this.postId,
    required this.departmentId,
    required this.groupId,
    required this.audienceKey,
    required this.targetedCount,
    required this.successCount,
    required this.failureCount,
    required this.summary,
    required this.dispatchedByUid,
    this.createdAtMillis = 0,
  });

  final String id;
  final String notificationId;
  final String postId;
  final String departmentId;
  final String groupId;
  final String audienceKey;
  final int targetedCount;
  final int successCount;
  final int failureCount;
  final String summary;
  final String dispatchedByUid;
  final int createdAtMillis;
}
