import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/audit/audit_model.dart';
import '../../../core/catalog/catalog_model.dart';
import '../../../core/identity/user_profile_model.dart';
import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/batch_commit_models.dart';
import '../../../core/model/notification_and_audit_models.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/roster/roster_model.dart';
import '../../../core/spreadsheet/import_security_hasher.dart';
import 'student_roster_import_analyzer.dart';

@immutable
class StudentImportUiState {
  const StudentImportUiState({
    this.isParsing = false,
    this.isCommitting = false,
    this.analysis,
    this.parseError,
    this.commitResult,
  });

  final bool isParsing;
  final bool isCommitting;
  final StudentRosterImportAnalysis? analysis;
  final String? parseError;
  final StudentRosterCommitResult? commitResult;

  StudentImportUiState copyWith({
    bool? isParsing,
    bool? isCommitting,
    StudentRosterImportAnalysis? analysis,
    bool clearAnalysis = false,
    String? parseError,
    bool clearParseError = false,
    StudentRosterCommitResult? commitResult,
    bool clearCommitResult = false,
  }) =>
      StudentImportUiState(
        isParsing: isParsing ?? this.isParsing,
        isCommitting: isCommitting ?? this.isCommitting,
        analysis: clearAnalysis ? null : (analysis ?? this.analysis),
        parseError: clearParseError ? null : (parseError ?? this.parseError),
        commitResult:
            clearCommitResult ? null : (commitResult ?? this.commitResult),
      );
}

@immutable
class RoleAssignmentPlan {
  const RoleAssignmentPlan({
    required this.newRole,
    required this.newStatus,
    required this.effectiveDepts,
    required this.effectiveCourses,
    required this.effectiveCanManageHeads,
    required this.effectiveCanApproveStudents,
    required this.effectiveCanManageContent,
    required this.effectiveExpiryMillis,
    required this.isRevocation,
  });

  final UserRole newRole;
  final VerificationStatus newStatus;
  final List<String> effectiveDepts;
  final List<String> effectiveCourses;
  final bool effectiveCanManageHeads;
  final bool effectiveCanApproveStudents;
  final bool effectiveCanManageContent;
  final int effectiveExpiryMillis;
  final bool isRevocation;
}

/// Pure-Dart RBAC and governance validation rules mirroring Kotlin `GovernancePolicy`.
abstract final class GovernancePolicy {
  static String validateStudentReview({
    required UserProfile actor,
    required UserProfile student,
    required VerificationStatus newStatus,
    required String reason,
  }) {
    if (!actor.canApproveStudentsIn(student.departmentId)) {
      throw StateError('لا يمكنك إدارة انتساب طلاب هذا القسم.');
    }
    if (student.role != UserRole.student && !actor.isSystemAdmin) {
      throw StateError(
        'لا يمكن تعديل حالة حساب غير طالب من شاشة مراجعة الطلاب.',
      );
    }
    final cleanReason = reason.trim();
    switch (newStatus) {
      case VerificationStatus.rejected:
      case VerificationStatus.suspended:
        if (cleanReason.length < 5 || cleanReason.length > 400) {
          throw ArgumentError(
            'يرجى توضيح سبب ${newStatus.arabicLabel} (5 أحرف على الأقل و400 حرف كحد أقصى).',
          );
        }
        return cleanReason;
      case VerificationStatus.approved:
        return '';
      case VerificationStatus.pending:
        return cleanReason.length > 400
            ? cleanReason.substring(0, 400)
            : cleanReason;
    }
  }

  static RoleAssignmentPlan validateRoleAssignment({
    required UserProfile actor,
    required UserProfile targetUser,
    required UserRole newRole,
    required VerificationStatus newStatus,
    required List<String> assignedDepartmentIds,
    bool canManageDepartmentHeads = false,
    List<String> assignedCourseCodes = const [],
    bool canApproveStudents = false,
    bool canManageContentAndSchedules = false,
    int delegationExpiresAtMillis = 0,
    int? nowMillis,
  }) {
    final now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    final cleanDepts = assignedDepartmentIds
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    final cleanCourses = assignedCourseCodes
        .map((e) => e.trim().toUpperCase())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    if (newRole == UserRole.systemAdmin) {
      throw StateError(
        'منح صلاحية مشرف النظام يتم عبر العملية الخادمية الموثوقة فقط (Admin SDK / Custom Claims).',
      );
    }
    if ((newRole == UserRole.departmentHead ||
            newRole == UserRole.dean ||
            newRole == UserRole.facultyMember) &&
        cleanDepts.isEmpty) {
      throw ArgumentError('يرجى تحديد قسم واحد على الأقل لهذه الصلاحية.');
    }
    if (newRole == UserRole.facultyMember && cleanCourses.isEmpty) {
      throw ArgumentError(
        'يرجى تحديد رمز مقرر واحد على الأقل لعضو هيئة التدريس (مثال: CS201).',
      );
    }
    if (delegationExpiresAtMillis > 0 && delegationExpiresAtMillis <= now) {
      throw ArgumentError(
        'تاريخ انتهاء التفويض يجب أن يكون في المستقبل أو غير محدود.',
      );
    }

    if (!actor.isSystemAdmin) {
      if (targetUser.uid == actor.uid) {
        throw StateError('لا يمكن تعديل صلاحياتك بنفسك.');
      }
      final isAuthorizedDean = actor.isDean &&
          actor.canManageDepartmentHeads &&
          actor.hasActiveDelegation(now);
      final isDepartmentHead = actor.isDepartmentHead;
      if (!isAuthorizedDean && !isDepartmentHead) {
        throw StateError(
          'تغيير الأدوار متاح لمشرف النظام أو العميد المفوض أو رئيس القسم (لأعضاء التدريس).',
        );
      }
      if (newRole == UserRole.dean ||
          canManageDepartmentHeads ||
          canApproveStudents ||
          canManageContentAndSchedules) {
        throw StateError(
          'منح صلاحيات العميد وتفويضاته حصر على مشرف النظام.',
        );
      }
      if (isDepartmentHead && !isAuthorizedDean) {
        if (newRole != UserRole.facultyMember && newRole != UserRole.student) {
          throw StateError(
            'يمكن لرئيس القسم تكليف أو إلغاء تكليف أعضاء هيئة التدريس فقط.',
          );
        }
        if (targetUser.role != UserRole.student &&
            targetUser.role != UserRole.facultyMember) {
          throw StateError(
            'لا يملك رئيس القسم صلاحية تعديل حساب عميد أو رئيس قسم آخر.',
          );
        }
      } else if (isAuthorizedDean) {
        if (targetUser.role == UserRole.dean ||
            targetUser.role == UserRole.systemAdmin) {
          throw StateError(
            'لا يملك العميد صلاحية تعديل حساب عميد آخر أو مشرف نظام.',
          );
        }
      }

      final scopeCheckDepts = newRole == UserRole.student
          ? (targetUser.assignedDepartmentIds.isNotEmpty
              ? targetUser.assignedDepartmentIds
              : [targetUser.departmentId].where((e) => e.trim().isNotEmpty).toList())
          : cleanDepts;
      if (scopeCheckDepts.isEmpty ||
          !scopeCheckDepts.every(actor.assignedDepartmentIds.contains)) {
        throw StateError(
          'لا يمكنك إسناد أو إدارة صلاحيات خارج الأقسام المسندة إليك.',
        );
      }
    }

    final isRevocation = newRole == UserRole.student;
    final effectiveDepts = isRevocation ? const <String>[] : cleanDepts;
    final effectiveCourses =
        newRole == UserRole.facultyMember ? cleanCourses : const <String>[];
    final effectiveHeads = newRole == UserRole.dean &&
        canManageDepartmentHeads &&
        actor.isSystemAdmin;
    final effectiveApproveStudents =
        newRole == UserRole.dean && canApproveStudents && actor.isSystemAdmin;
    final effectiveManageContent = newRole == UserRole.dean &&
        canManageContentAndSchedules &&
        actor.isSystemAdmin;
    final hasAnyDeanFlag =
        effectiveHeads || effectiveApproveStudents || effectiveManageContent;
    final effectiveExpiry = (newRole == UserRole.dean && hasAnyDeanFlag)
        ? delegationExpiresAtMillis
        : 0;

    return RoleAssignmentPlan(
      newRole: newRole,
      newStatus: newStatus,
      effectiveDepts: effectiveDepts,
      effectiveCourses: effectiveCourses,
      effectiveCanManageHeads: effectiveHeads,
      effectiveCanApproveStudents: effectiveApproveStudents,
      effectiveCanManageContent: effectiveManageContent,
      effectiveExpiryMillis: effectiveExpiry,
      isRevocation: isRevocation,
    );
  }

  static void validateAffiliationReview({
    required UserProfile actor,
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
  }) {
    final canManage = actor.canApproveStudentsIn(request.currentDepartmentId) ||
        actor.canApproveStudentsIn(request.requestedDepartmentId);
    if (!canManage) {
      throw StateError(
        'ليست لديك صلاحية مراجعة طلبات تعديل الانتساب لهذا القسم.',
      );
    }
    if (decision == AffiliationRequestStatus.approved &&
        request.requestedDepartmentId != request.currentDepartmentId &&
        !actor.isSystemAdmin) {
      throw StateError('نقل الطالب إلى قسم آخر يتطلب اعتماد مسؤول النظام.');
    }
  }
}

abstract interface class GovernanceModel {
  Stream<List<UserProfile>> observeAllUsers();
  Stream<List<UserProfile>> observeDepartmentUsers(String departmentId);
  Stream<List<StudentRosterEntry>> observeAllRoster();
  Stream<List<StudentRosterEntry>> observeDepartmentRoster(String departmentId);
  Stream<List<ImportBatchRecord>> observeImportBatches(String? departmentId);
  Stream<List<AffiliationChangeRequest>> observeAffiliationChangeRequests(
    String? departmentId,
  );
  Stream<List<AuditLogEntry>> observeAuditLogs(String? departmentId);

  Future<void> reviewStudentWithPolicy({
    required UserProfile actor,
    required UserProfile student,
    required VerificationStatus newStatus,
    String reason = '',
  });

  Future<void> assignRoleWithPolicy({
    required UserProfile actor,
    required UserProfile targetUser,
    required UserRole newRole,
    required VerificationStatus newStatus,
    required List<String> assignedDepartmentIds,
    bool canManageDepartmentHeads = false,
    List<String> assignedCourseCodes = const [],
    bool canApproveStudents = false,
    bool canManageContentAndSchedules = false,
    int delegationExpiresAtMillis = 0,
  });

  Future<void> saveDepartment({
    required UserProfile actor,
    required Department department,
  });

  Future<void> saveMajor({
    required UserProfile actor,
    required Major major,
  });

  Future<void> saveStudyGroup({
    required UserProfile actor,
    required StudyGroup studyGroup,
  });

  Future<StudentRosterCommitResult> commitStudentRosterImport({
    required UserProfile actor,
    required String authorizedDepartmentId,
    required StudentRosterImportAnalysis preview,
  });

  Future<void> reviewAffiliationChangeRequest({
    required UserProfile actor,
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
    required String reviewNote,
  });
}

class FirestoreGovernanceModel implements GovernanceModel {
  FirestoreGovernanceModel({
    required this.userProfileModel,
    required this.catalogModel,
    required this.rosterModel,
    required this.auditModel,
  });

  final UserProfileModel userProfileModel;
  final CatalogModel catalogModel;
  final RosterModel rosterModel;
  final AuditModel auditModel;

  @override
  Stream<List<UserProfile>> observeAllUsers() =>
      userProfileModel.observeAllUsers();

  @override
  Stream<List<UserProfile>> observeDepartmentUsers(String departmentId) =>
      userProfileModel.observeDepartmentUsers(departmentId);

  @override
  Stream<List<StudentRosterEntry>> observeAllRoster() =>
      rosterModel.observeAllRoster();

  @override
  Stream<List<StudentRosterEntry>> observeDepartmentRoster(
    String departmentId,
  ) =>
      rosterModel.observeDepartmentRoster(departmentId);

  @override
  Stream<List<ImportBatchRecord>> observeImportBatches(String? departmentId) =>
      rosterModel.observeImportBatches(departmentId);

  @override
  Stream<List<AffiliationChangeRequest>> observeAffiliationChangeRequests(
    String? departmentId,
  ) =>
      rosterModel.observeAffiliationChangeRequests(departmentId);

  @override
  Stream<List<AuditLogEntry>> observeAuditLogs(String? departmentId) =>
      auditModel.observeAuditLogs(departmentId);

  @override
  Future<void> reviewStudentWithPolicy({
    required UserProfile actor,
    required UserProfile student,
    required VerificationStatus newStatus,
    String reason = '',
  }) async {
    final effectiveReason = GovernancePolicy.validateStudentReview(
      actor: actor,
      student: student,
      newStatus: newStatus,
      reason: reason,
    );
    await userProfileModel.updateVerificationStatus(
      targetUid: student.uid,
      newStatus: newStatus,
      reason: effectiveReason,
    );
    final reasonPart =
        effectiveReason.isNotEmpty ? ' — السبب: $effectiveReason' : '';
    await auditModel.recordLog(
      action: 'STUDENT_${newStatus.wireName}',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: student.departmentId.trim().isEmpty
          ? 'SYSTEM'
          : student.departmentId,
      targetType: 'USER',
      targetId: student.uid,
      summary:
          'تحديث حالة انتساب ${student.displayName} إلى ${newStatus.arabicLabel}$reasonPart',
    );
  }

  @override
  Future<void> assignRoleWithPolicy({
    required UserProfile actor,
    required UserProfile targetUser,
    required UserRole newRole,
    required VerificationStatus newStatus,
    required List<String> assignedDepartmentIds,
    bool canManageDepartmentHeads = false,
    List<String> assignedCourseCodes = const [],
    bool canApproveStudents = false,
    bool canManageContentAndSchedules = false,
    int delegationExpiresAtMillis = 0,
  }) async {
    final plan = GovernancePolicy.validateRoleAssignment(
      actor: actor,
      targetUser: targetUser,
      newRole: newRole,
      newStatus: newStatus,
      assignedDepartmentIds: assignedDepartmentIds,
      canManageDepartmentHeads: canManageDepartmentHeads,
      assignedCourseCodes: assignedCourseCodes,
      canApproveStudents: canApproveStudents,
      canManageContentAndSchedules: canManageContentAndSchedules,
      delegationExpiresAtMillis: delegationExpiresAtMillis,
    );
    await userProfileModel.assignRoleAndDepartments(
      targetUid: targetUser.uid,
      role: plan.newRole,
      verificationStatus: plan.newStatus,
      assignedDepartmentIds: plan.effectiveDepts,
      canManageDepartmentHeads: plan.effectiveCanManageHeads,
      assignedCourseCodes: plan.effectiveCourses,
      canApproveStudents: plan.effectiveCanApproveStudents,
      canManageContentAndSchedules: plan.effectiveCanManageContent,
      delegationExpiresAtMillis: plan.effectiveExpiryMillis,
    );
    final auditDept = plan.effectiveDepts.isNotEmpty
        ? plan.effectiveDepts.first
        : (targetUser.departmentId.trim().isEmpty
            ? 'SYSTEM'
            : targetUser.departmentId);
    final action = plan.isRevocation
        ? 'ROLE_REVOKED_TO_STUDENT'
        : 'ROLE_ASSIGNED_${plan.newRole.wireName}';
    final details = <String>[
      if (plan.effectiveCourses.isNotEmpty)
        'المقررات: ${plan.effectiveCourses.join(", ")}',
      if (plan.effectiveCanManageHeads) 'إدارة الرؤساء',
      if (plan.effectiveCanApproveStudents) 'اعتماد الطلاب',
      if (plan.effectiveCanManageContent) 'إدارة المحتوى والجداول',
      if (plan.effectiveExpiryMillis > 0) 'تفويض مؤقت',
    ].join(' • ');
    final summary = plan.isRevocation
        ? 'إلغاء التكليف وإرجاع ${targetUser.displayName} إلى طالب'
        : 'تحديث صلاحية ${targetUser.displayName} إلى ${plan.newRole.arabicLabel}${details.isNotEmpty ? " ($details)" : ""}';

    await auditModel.recordLog(
      action: action,
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: auditDept,
      targetType: 'USER',
      targetId: targetUser.uid,
      summary: summary,
      scope: plan.effectiveDepts.join(','),
    );
  }

  @override
  Future<void> saveDepartment({
    required UserProfile actor,
    required Department department,
  }) async {
    if (!actor.isSystemAdmin) {
      throw StateError('إضافة الأقسام متاحة لمسؤول النظام فقط.');
    }
    if (department.nameAr.trim().length < 2 || department.code.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال اسم القسم والرمز.');
    }
    final normalized = department.copyWith(
      nameAr: department.nameAr.trim(),
      code: department.code.trim().toUpperCase(),
    );
    await catalogModel.saveDepartment(normalized);
    await auditModel.recordLog(
      action: 'DEPARTMENT_SAVED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId:
          normalized.id.trim().isEmpty ? 'SYSTEM' : normalized.id,
      targetType: 'DEPARTMENT',
      targetId: normalized.code,
      summary:
          'حفظ القسم الأكاديمي ${normalized.nameAr} (${normalized.code})',
      scope: normalized.collegeId,
    );
  }

  @override
  Future<void> saveMajor({
    required UserProfile actor,
    required Major major,
  }) async {
    if (!actor.canManageDepartment(major.departmentId)) {
      throw StateError('ليست لديك صلاحية إدارة تخصصات هذا القسم.');
    }
    if (major.nameAr.trim().length < 2 || major.departmentId.trim().isEmpty) {
      throw ArgumentError('يرجى اختيار القسم وإدخال اسم التخصص.');
    }
    final normalized = major.copyWith(nameAr: major.nameAr.trim());
    await catalogModel.saveMajor(normalized);
    await auditModel.recordLog(
      action: 'MAJOR_SAVED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: normalized.departmentId,
      targetType: 'MAJOR',
      targetId: normalized.id.trim().isEmpty
          ? (normalized.nameAr.length > 40
              ? normalized.nameAr.substring(0, 40)
              : normalized.nameAr)
          : normalized.id,
      summary: 'حفظ التخصص الأكاديمي ${normalized.nameAr}',
      scope: normalized.departmentId,
    );
  }

  @override
  Future<void> saveStudyGroup({
    required UserProfile actor,
    required StudyGroup studyGroup,
  }) async {
    if (!actor.canManageDepartmentContentIn(studyGroup.departmentId)) {
      throw StateError('ليست لديك صلاحية إدارة مجموعات هذا القسم.');
    }
    if (studyGroup.nameAr.trim().isEmpty) {
      throw ArgumentError('يرجى إدخال اسم المجموعة الدراسية.');
    }
    final deptPart = studyGroup.departmentId.length > 12
        ? studyGroup.departmentId.substring(0, 12)
        : studyGroup.departmentId;
    final rng = Random.secure().nextInt(0xFFFFFF).toRadixString(16);
    final normalized = studyGroup.copyWith(
      id: studyGroup.id.trim().isEmpty
          ? 'grp_${deptPart}_$rng'
          : studyGroup.id,
      nameAr: studyGroup.nameAr.trim(),
      code: studyGroup.code.trim().isNotEmpty
          ? studyGroup.code.trim().toUpperCase()
          : (studyGroup.nameAr.trim().length > 8
              ? studyGroup.nameAr.trim().substring(0, 8)
              : studyGroup.nameAr.trim()),
    );
    await catalogModel.saveStudyGroup(normalized);
    await auditModel.recordLog(
      action: 'STUDY_GROUP_SAVED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: normalized.departmentId,
      targetType: 'GROUP',
      targetId: normalized.id,
      summary:
          'حفظ المجموعة الدراسية ${normalized.nameAr} (${normalized.code})',
      scope: normalized.departmentId,
    );
  }

  @override
  Future<StudentRosterCommitResult> commitStudentRosterImport({
    required UserProfile actor,
    required String authorizedDepartmentId,
    required StudentRosterImportAnalysis preview,
  }) async {
    if (!actor.canManageDepartmentContentIn(authorizedDepartmentId)) {
      throw StateError('ليست لديك صلاحية استيراد كشوف طلاب هذا القسم.');
    }
    final actionable = preview.rows
        .where(
          (r) =>
              r.status == StudentImportRowStatus.newEntry ||
              r.status == StudentImportRowStatus.updateProposed,
        )
        .toList();
    if (actionable.isEmpty) {
      throw ArgumentError(
        'لا توجد سجلات صالحة وجاهزة للاعتماد في هذه المعاينة.',
      );
    }

    final rng = Random.secure().nextInt(0xFFFFFF).toRadixString(16);
    final batchId = 'imp_stu_${DateTime.now().millisecondsSinceEpoch}_$rng';
    final entries = <StudentRosterEntry>[];
    final plainCodes = <String, String>{};

    for (final row in actionable) {
      final resolved = row.resolvedEntry;
      if (resolved == null) continue;
      final existing = row.existingEntry;
      final plainCode = row.plainActivationCode.trim().isNotEmpty
          ? row.plainActivationCode.trim()
          : ((existing == null || existing.activationCodeSha256.trim().isEmpty)
              ? _generateShortActivationCode(resolved.studentNumber)
              : null);

      final hash = (plainCode != null && plainCode.isNotEmpty)
          ? ImportSecurityHasher.buildActivationTicketKey(
              resolved.studentNumber,
              plainCode,
            )
          : (existing?.activationCodeSha256 ?? '');

      if (plainCode != null && plainCode.isNotEmpty) {
        plainCodes[resolved.studentNumber] = plainCode;
      }

      entries.add(
        resolved.copyWith(
          activationCodeSha256: hash,
          boundUid: existing?.boundUid ?? '',
          verificationMethod:
              existing?.verificationMethod ?? resolved.verificationMethod,
          importBatchId: batchId,
        ),
      );
    }

    final skippedCount = preview.rows
        .where((r) => r.status == StudentImportRowStatus.unchanged)
        .length;
    final preFailedCount = preview.rows
        .where(
          (r) =>
              r.status == StudentImportRowStatus.error ||
              r.status == StudentImportRowStatus.duplicateInFile ||
              r.status == StudentImportRowStatus.conflictBound,
        )
        .length;

    final outcome = await rosterModel.commitStudentRosterBatch(
      entriesToUpsert: entries,
      plainActivationCodesByStudentNumber: plainCodes,
      departmentId: authorizedDepartmentId,
      fileName: preview.fileName,
      totalRows: preview.totalRows,
      skippedCount: skippedCount,
      preFailedCount: preFailedCount,
      actorUid: actor.uid,
      actorName: actor.displayName,
      batchId: batchId,
    );

    await auditModel.recordLog(
      action: 'ROSTER_IMPORT_COMMITTED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: authorizedDepartmentId,
      targetType: 'ROSTER',
      targetId: batchId,
      summary:
          'استيراد طلاب (${preview.fileName}): تم حفظ ${outcome.createdCount}، تخطي $skippedCount، مرفوض ${outcome.failedCount}',
      outcome: outcome.failedCount > 0 ? 'PARTIAL' : 'SUCCESS',
      scope: authorizedDepartmentId,
    );

    return StudentRosterCommitResult(
      batchOutcome: outcome,
      issuedActivationCodes: plainCodes,
    );
  }

  @override
  Future<void> reviewAffiliationChangeRequest({
    required UserProfile actor,
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
    required String reviewNote,
  }) async {
    GovernancePolicy.validateAffiliationReview(
      actor: actor,
      request: request,
      decision: decision,
    );
    await rosterModel.reviewAffiliationChangeRequest(
      request: request,
      decision: decision,
      reviewerUid: actor.uid,
      reviewNote: reviewNote.trim(),
    );
    await auditModel.recordLog(
      action: 'AFFILIATION_REQ_${decision.wireName}',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: request.currentDepartmentId.trim().isEmpty
          ? request.requestedDepartmentId
          : request.currentDepartmentId,
      targetType: 'USER',
      targetId: request.uid,
      summary:
          '${decision == AffiliationRequestStatus.approved ? "اعتماد" : "رفض"} طلب تعديل انتساب ${request.studentName}',
      scope: request.requestedDepartmentId,
    );
  }

  static String _generateShortActivationCode(String studentNumber) {
    final nonce = Random.secure().nextInt(0xFFFFFFFF);
    return ImportSecurityHasher.sha256Hex('$studentNumber:$nonce')
        .substring(0, 6)
        .toUpperCase();
  }
}
