import 'package:flutter/foundation.dart';

import 'academic_enums.dart';
import 'roster_and_import_models.dart';

@immutable
class AuthUserSession {
  const AuthUserSession({
    required this.uid,
    required this.displayName,
    required this.email,
  });

  final String uid;
  final String displayName;
  final String email;
}

@immutable
sealed class RosterClaimOutcome {
  const RosterClaimOutcome();
}

@immutable
final class RosterBoundSuccess extends RosterClaimOutcome {
  const RosterBoundSuccess({
    required this.rosterEntry,
    required this.method,
  });

  final StudentRosterEntry rosterEntry;
  final StudentVerificationMethod method;
}

@immutable
final class RosterPendingManualReview extends RosterClaimOutcome {
  const RosterPendingManualReview({
    required this.reasonAr,
    this.matchedEntry,
  });

  final String reasonAr;
  final StudentRosterEntry? matchedEntry;
}

@immutable
final class RosterConflictBlocked extends RosterClaimOutcome {
  const RosterConflictBlocked(this.reasonAr);

  final String reasonAr;
}

@immutable
class BatchCommitOutcome {
  const BatchCommitOutcome({
    required this.batchId,
    required this.createdCount,
    required this.updatedCount,
    required this.skippedCount,
    required this.failedCount,
    this.failedDetails = const [],
  });

  final String batchId;
  final int createdCount;
  final int updatedCount;
  final int skippedCount;
  final int failedCount;
  final List<String> failedDetails;
}

@immutable
class UploadedFileResult {
  const UploadedFileResult({
    required this.storagePath,
    required this.downloadUrl,
    required this.sanitizedFileName,
    required this.sizeBytes,
    required this.mimeType,
  });

  final String storagePath;
  final String downloadUrl;
  final String sanitizedFileName;
  final int sizeBytes;
  final String mimeType;
}

@immutable
class StudentRosterCommitResult {
  const StudentRosterCommitResult({
    required this.batchOutcome,
    this.issuedActivationCodes = const {},
  });

  final BatchCommitOutcome batchOutcome;
  final Map<String, String> issuedActivationCodes;
}

@immutable
class SchedulePublishCommitResult {
  const SchedulePublishCommitResult({
    required this.batchOutcome,
    this.publishedAnnouncementId,
    required this.dispatchAttempted,
    required this.dispatchSucceeded,
    this.dispatchErrorMessage,
    this.targetedStudentCount = 0,
  });

  final BatchCommitOutcome batchOutcome;
  final String? publishedAnnouncementId;
  final bool dispatchAttempted;
  final bool dispatchSucceeded;
  final String? dispatchErrorMessage;
  final int targetedStudentCount;
}
