import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'academic_enums.dart';
import 'roster_and_import_models.dart';
import 'user_profile.dart';

@immutable
class PostAttachment {
  const PostAttachment({
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.urlOrReference,
  });

  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String urlOrReference;

  String get formattedSize {
    if (sizeBytes <= 0) return 'مرجع مرفق';
    if (sizeBytes < 1024) return '$sizeBytes بايت';
    if (sizeBytes < 1024 * 1024) return '${sizeBytes ~/ 1024} ك.ب';
    return '${(sizeBytes / (1024.0 * 1024.0)).toStringAsFixed(1)} م.ب';
  }
}

@immutable
class UploadProgressState {
  const UploadProgressState({
    this.isUploading = false,
    this.progress = 0.0,
    this.statusLabel = '',
    this.completedFiles = 0,
    this.totalFiles = 0,
  });

  final bool isUploading;
  final double progress;
  final String statusLabel;
  final int completedFiles;
  final int totalFiles;
}

@immutable
class AcademicPost {
  const AcademicPost({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
    required this.status,
    required this.collegeId,
    required this.departmentId,
    required this.majorId,
    this.groupId = '',
    required this.academicYear,
    required this.audienceKey,
    this.scope = AcademicPostScope.department,
    this.courseCode = '',
    this.isSharedCourse = false,
    this.dueAtMillis,
    this.courseName,
    this.taskInstructions,
    this.attachments = const [],
    this.notifyAudience = true,
    this.pinned = false,
    this.announcementType = AnnouncementType.generalNews,
    required this.createdByUid,
    required this.createdByName,
    required this.updatedByUid,
    this.createdAtMillis = 0,
    this.publishedAtMillis,
    this.updatedAtMillis = 0,
  });

  final String id;
  final String title;
  final String content;
  final PostCategory category;
  final PostStatus status;
  final String collegeId;
  final String departmentId;
  final String majorId;
  final String groupId;
  final AcademicYear academicYear;
  final String audienceKey;
  final AcademicPostScope scope;
  final String courseCode;
  final bool isSharedCourse;
  final int? dueAtMillis;
  final String? courseName;
  final String? taskInstructions;
  final List<PostAttachment> attachments;
  final bool notifyAudience;
  final bool pinned;
  final AnnouncementType announcementType;
  final String createdByUid;
  final String createdByName;
  final String updatedByUid;
  final int createdAtMillis;
  final int? publishedAtMillis;
  final int updatedAtMillis;

  static const String universityAudienceKey = 'UNIVERSITY';
  static const int maxAttachmentSizeBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxAttachments = 5;

  static const Set<String> allowedMimeTypes = {
    'application/pdf',
    'image/png',
    'image/jpeg',
    'image/webp',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'text/plain',
  };

  /// Matches `expectedAudienceKey(...)` in `firestore.rules`.
  static String buildAudienceKey({
    required String departmentId,
    required String majorId,
    required AcademicYear academicYear,
    String groupId = '',
    AcademicPostScope scope = AcademicPostScope.department,
  }) {
    if (scope == AcademicPostScope.university) {
      return universityAudienceKey;
    }
    final sb = StringBuffer('dept:$departmentId');
    if (majorId.trim().isNotEmpty) {
      sb.write('|major:$majorId');
    }
    if (groupId.trim().isNotEmpty) {
      sb.write('|group:$groupId');
    }
    if (academicYear != AcademicYear.all) {
      sb.write('|year:${academicYear.wireName}');
    }
    return sb.toString();
  }

  static int estimateTargetAudienceCount({
    required String departmentId,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required List<UserProfile> approvedUsers,
    required List<StudentRosterEntry> roster,
    AcademicPostScope scope = AcademicPostScope.department,
    bool isSharedCourse = false,
  }) {
    if (scope == AcademicPostScope.university) {
      final matchingApproved = approvedUsers
          .where((u) => u.isApproved && !u.isStaff && !u.isFacultyMember)
          .length;
      final matchingRoster = roster.where((r) => r.active).length;
      return math.max(matchingApproved, matchingRoster);
    }
    final effectiveMajorId = isSharedCourse ? '' : majorId;
    final effectiveGroupId = isSharedCourse ? '' : groupId;
    final matchingApproved = approvedUsers.where((u) {
      return u.isApproved &&
          !u.isStaff &&
          !u.isFacultyMember &&
          u.departmentId == departmentId &&
          (effectiveMajorId.trim().isEmpty || u.majorId == effectiveMajorId) &&
          (effectiveGroupId.trim().isEmpty || u.groupId == effectiveGroupId) &&
          (academicYear == AcademicYear.all || u.academicYear == academicYear);
    }).length;
    final matchingRoster = roster.where((r) {
      return r.active &&
          r.departmentId == departmentId &&
          (effectiveMajorId.trim().isEmpty || r.majorId == effectiveMajorId) &&
          (effectiveGroupId.trim().isEmpty || r.groupId == effectiveGroupId) &&
          (academicYear == AcademicYear.all || r.academicYear == academicYear);
    }).length;
    return math.max(matchingApproved, matchingRoster);
  }
}
