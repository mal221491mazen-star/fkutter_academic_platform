import 'package:flutter/foundation.dart';

import 'academic_enums.dart';

/// User profile model and RBAC helpers mirroring Kotlin `core/model/UserProfile.kt`.
@immutable
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.studentNumber,
    required this.role,
    required this.verificationStatus,
    required this.collegeId,
    required this.departmentId,
    required this.majorId,
    this.groupId = '',
    required this.academicYear,
    this.assignedDepartmentIds = const [],
    this.assignedCourseCodes = const [],
    this.canManageDepartmentHeads = false,
    this.canApproveStudents = false,
    this.canManageContentAndSchedules = false,
    this.delegationExpiresAtMillis = 0,
    this.statusReason = '',
    this.rosterBound = false,
    this.notificationsEnabled = true,
    this.createdAtMillis = 0,
    this.updatedAtMillis = 0,
  });

  final String uid;
  final String displayName;
  final String studentNumber;
  final UserRole role;
  final VerificationStatus verificationStatus;
  final String collegeId;
  final String departmentId;
  final String majorId;
  final String groupId;
  final AcademicYear academicYear;
  final List<String> assignedDepartmentIds;
  final List<String> assignedCourseCodes;
  final bool canManageDepartmentHeads;
  final bool canApproveStudents;
  final bool canManageContentAndSchedules;
  final int delegationExpiresAtMillis;
  final String statusReason;
  final bool rosterBound;
  final bool notificationsEnabled;
  final int createdAtMillis;
  final int updatedAtMillis;

  bool get isApproved => verificationStatus == VerificationStatus.approved;

  bool get isFacultyMember => role == UserRole.facultyMember && isApproved;

  bool get isDepartmentHead => role == UserRole.departmentHead && isApproved;

  bool get isDean => role == UserRole.dean && isApproved;

  bool get isSystemAdmin => role == UserRole.systemAdmin && isApproved;

  bool get isStaff => isSystemAdmin || isDean || isDepartmentHead;

  bool hasActiveDelegation([int? nowMillis]) {
    final now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    return delegationExpiresAtMillis == 0 || delegationExpiresAtMillis > now;
  }

  bool hasExpiredDelegation([int? nowMillis]) {
    final now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    return isDean &&
        (canManageDepartmentHeads ||
            canApproveStudents ||
            canManageContentAndSchedules) &&
        delegationExpiresAtMillis > 0 &&
        delegationExpiresAtMillis <= now;
  }

  bool canViewDepartment(String targetDepartmentId) =>
      isSystemAdmin ||
      ((isDean || isDepartmentHead || isFacultyMember) &&
          assignedDepartmentIds.contains(targetDepartmentId));

  bool canApproveStudentsIn(String targetDepartmentId, [int? nowMillis]) =>
      isSystemAdmin ||
      (isDepartmentHead && assignedDepartmentIds.contains(targetDepartmentId)) ||
      (isDean &&
          canApproveStudents &&
          hasActiveDelegation(nowMillis) &&
          assignedDepartmentIds.contains(targetDepartmentId));

  bool canManageDepartmentContentIn(
    String targetDepartmentId, [
    int? nowMillis,
  ]) =>
      isSystemAdmin ||
      (isDepartmentHead && assignedDepartmentIds.contains(targetDepartmentId)) ||
      (isDean &&
          canManageContentAndSchedules &&
          hasActiveDelegation(nowMillis) &&
          assignedDepartmentIds.contains(targetDepartmentId));

  bool canManageDepartment(String targetDepartmentId) =>
      canManageDepartmentContentIn(targetDepartmentId);

  bool canManageDepartmentHeadsIn(
    String targetDepartmentId, [
    int? nowMillis,
  ]) =>
      isSystemAdmin ||
      (isDean &&
          canManageDepartmentHeads &&
          hasActiveDelegation(nowMillis) &&
          assignedDepartmentIds.contains(targetDepartmentId));

  bool canManageCourse(
    String targetDepartmentId,
    String? courseCode, [
    int? nowMillis,
  ]) {
    if (canManageDepartmentContentIn(targetDepartmentId, nowMillis)) {
      return true;
    }
    if (!isFacultyMember ||
        !assignedDepartmentIds.contains(targetDepartmentId)) {
      return false;
    }
    final clean = (courseCode ?? '').trim().toUpperCase();
    return clean.isNotEmpty &&
        assignedCourseCodes.any((c) => c.trim().toUpperCase() == clean);
  }

  bool canCreateAnyCourseContent(
    String targetDepartmentId, [
    int? nowMillis,
  ]) =>
      canManageDepartmentContentIn(targetDepartmentId, nowMillis) ||
      (isFacultyMember &&
          assignedDepartmentIds.contains(targetDepartmentId) &&
          assignedCourseCodes.isNotEmpty);

  bool isIdentityLockedForStudentEdit() =>
      !isStaff && !isFacultyMember && (rosterBound || isApproved);

  /// Generates the exact audience keys checked by `firestore.rules` `whereIn` queries
  /// (includes `UNIVERSITY` plus up to 8 department-scoped combinations).
  List<String> studentAudienceKeys() {
    if (departmentId.trim().isEmpty) return const [];
    final yearName = academicYear.wireName;
    final keys = <String>{
      'UNIVERSITY',
      'dept:$departmentId',
      'dept:$departmentId|year:$yearName',
    };
    if (majorId.trim().isNotEmpty) {
      keys.add('dept:$departmentId|major:$majorId');
      keys.add('dept:$departmentId|major:$majorId|year:$yearName');
    }
    if (groupId.trim().isNotEmpty) {
      keys.add('dept:$departmentId|group:$groupId');
      keys.add('dept:$departmentId|group:$groupId|year:$yearName');
      if (majorId.trim().isNotEmpty) {
        keys.add('dept:$departmentId|major:$majorId|group:$groupId');
        keys.add(
          'dept:$departmentId|major:$majorId|group:$groupId|year:$yearName',
        );
      }
    }
    return keys.toList(growable: false);
  }

  UserProfile copyWith({
    String? uid,
    String? displayName,
    String? studentNumber,
    UserRole? role,
    VerificationStatus? verificationStatus,
    String? collegeId,
    String? departmentId,
    String? majorId,
    String? groupId,
    AcademicYear? academicYear,
    List<String>? assignedDepartmentIds,
    List<String>? assignedCourseCodes,
    bool? canManageDepartmentHeads,
    bool? canApproveStudents,
    bool? canManageContentAndSchedules,
    int? delegationExpiresAtMillis,
    String? statusReason,
    bool? rosterBound,
    bool? notificationsEnabled,
    int? createdAtMillis,
    int? updatedAtMillis,
  }) =>
      UserProfile(
        uid: uid ?? this.uid,
        displayName: displayName ?? this.displayName,
        studentNumber: studentNumber ?? this.studentNumber,
        role: role ?? this.role,
        verificationStatus: verificationStatus ?? this.verificationStatus,
        collegeId: collegeId ?? this.collegeId,
        departmentId: departmentId ?? this.departmentId,
        majorId: majorId ?? this.majorId,
        groupId: groupId ?? this.groupId,
        academicYear: academicYear ?? this.academicYear,
        assignedDepartmentIds:
            assignedDepartmentIds ?? this.assignedDepartmentIds,
        assignedCourseCodes: assignedCourseCodes ?? this.assignedCourseCodes,
        canManageDepartmentHeads:
            canManageDepartmentHeads ?? this.canManageDepartmentHeads,
        canApproveStudents: canApproveStudents ?? this.canApproveStudents,
        canManageContentAndSchedules:
            canManageContentAndSchedules ?? this.canManageContentAndSchedules,
        delegationExpiresAtMillis:
            delegationExpiresAtMillis ?? this.delegationExpiresAtMillis,
        statusReason: statusReason ?? this.statusReason,
        rosterBound: rosterBound ?? this.rosterBound,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        createdAtMillis: createdAtMillis ?? this.createdAtMillis,
        updatedAtMillis: updatedAtMillis ?? this.updatedAtMillis,
      );
}
