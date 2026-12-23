import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/academic_functions_client.dart';
import '../config/firestore_error_handler.dart';
import '../identity/user_profile_model.dart';
import '../model/academic_enums.dart';
import '../model/batch_commit_models.dart';
import '../model/roster_and_import_models.dart';
import '../spreadsheet/import_security_hasher.dart';

abstract final class RosterAndImportDtos {
  static StudentRosterEntry rosterFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final updatedAt = data['updatedAt'];
    final numRaw = (data['studentNumber'] as String?) ?? '';
    return StudentRosterEntry(
      studentNumber: numRaw.trim().isEmpty ? doc.id : numRaw,
      fullName: (data['fullName'] as String?) ?? '',
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      majorId: (data['majorId'] as String?) ?? '',
      groupId: (data['groupId'] as String?) ?? '',
      academicYear: AcademicYear.fromRaw(data['academicYear'] as String?),
      universityEmail: (data['universityEmail'] as String?) ?? '',
      activationCodeSha256: (data['activationCodeSha256'] as String?) ?? '',
      boundUid: (data['boundUid'] as String?) ?? '',
      verificationMethod:
          StudentVerificationMethod.fromRaw(data['verificationMethod'] as String?),
      importBatchId: (data['importBatchId'] as String?) ?? '',
      active: (data['active'] as bool?) ?? true,
      updatedAtMillis:
          updatedAt is Timestamp ? updatedAt.millisecondsSinceEpoch : 0,
    );
  }

  static Map<String, dynamic> rosterToMap(
    StudentRosterEntry entry,
    String batchId,
  ) =>
      {
        'studentNumber': entry.studentNumber,
        'fullName': entry.fullName,
        'collegeId': entry.collegeId,
        'departmentId': entry.departmentId,
        'majorId': entry.majorId,
        'groupId': entry.groupId,
        'academicYear': entry.academicYear.wireName,
        'universityEmail': entry.universityEmail,
        'activationCodeSha256': entry.activationCodeSha256,
        'boundUid': entry.boundUid,
        'verificationMethod': entry.verificationMethod.wireName,
        'importBatchId': batchId,
        'active': entry.active,
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static AffiliationChangeRequest affiliationRequestFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];
    return AffiliationChangeRequest(
      id: doc.id,
      uid: (data['uid'] as String?) ?? '',
      studentName: (data['studentName'] as String?) ?? '',
      currentStudentNumber: (data['currentStudentNumber'] as String?) ?? '',
      currentDepartmentId: (data['currentDepartmentId'] as String?) ?? '',
      requestedStudentNumber: (data['requestedStudentNumber'] as String?) ?? '',
      requestedCollegeId: (data['requestedCollegeId'] as String?) ?? '',
      requestedDepartmentId: (data['requestedDepartmentId'] as String?) ?? '',
      requestedMajorId: (data['requestedMajorId'] as String?) ?? '',
      requestedGroupId: (data['requestedGroupId'] as String?) ?? '',
      requestedAcademicYear:
          AcademicYear.fromRaw(data['requestedAcademicYear'] as String?),
      reason: (data['reason'] as String?) ?? '',
      status: AffiliationRequestStatus.fromRaw(data['status'] as String?),
      reviewedByUid: (data['reviewedByUid'] as String?) ?? '',
      reviewNote: (data['reviewNote'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
      updatedAtMillis:
          updatedAt is Timestamp ? updatedAt.millisecondsSinceEpoch : 0,
    );
  }

  static ImportBatchRecord importBatchFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    return ImportBatchRecord(
      id: doc.id,
      importType: (data['importType'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      fileName: (data['fileName'] as String?) ?? '',
      totalRows: (data['totalRows'] as num?)?.toInt() ?? 0,
      createdCount: (data['createdCount'] as num?)?.toInt() ?? 0,
      updatedCount: (data['updatedCount'] as num?)?.toInt() ?? 0,
      skippedCount: (data['skippedCount'] as num?)?.toInt() ?? 0,
      failedCount: (data['failedCount'] as num?)?.toInt() ?? 0,
      partialFailureSummary: (data['partialFailureSummary'] as String?) ?? '',
      uploadedByUid: (data['uploadedByUid'] as String?) ?? '',
      uploadedByName: (data['uploadedByName'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
    );
  }
}

abstract interface class RosterModel {
  Stream<List<StudentRosterEntry>> observeDepartmentRoster(String departmentId);
  Stream<List<StudentRosterEntry>> observeAllRoster();
  Stream<List<ImportBatchRecord>> observeImportBatches(String? departmentId);
  Stream<List<AffiliationChangeRequest>> observeAffiliationChangeRequests(
    String? departmentId,
  );
  Stream<List<AffiliationChangeRequest>> observeMyAffiliationChangeRequests(
    String uid,
  );

  Future<RosterClaimOutcome> attemptRosterSelfBind({
    required AuthUserSession session,
    required String displayName,
    required String studentNumber,
    String? activationCode,
  });

  Future<BatchCommitOutcome> commitStudentRosterBatch({
    required List<StudentRosterEntry> entriesToUpsert,
    required Map<String, String> plainActivationCodesByStudentNumber,
    required String departmentId,
    required String fileName,
    required int totalRows,
    required int skippedCount,
    required int preFailedCount,
    required String actorUid,
    required String actorName,
    required String batchId,
  });

  Future<void> recordScheduleImportBatch(ImportBatchRecord record);
  Future<String> submitAffiliationChangeRequest(
    AffiliationChangeRequest request,
  );
  Future<void> reviewAffiliationChangeRequest({
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
    required String reviewerUid,
    required String reviewNote,
  });
}

class FirestoreRosterModel implements RosterModel {
  FirestoreRosterModel({
    required this.db,
    FirebaseAuth? auth,
    this.functionsClient,
  }) : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final AcademicFunctionsClient? functionsClient;

  static String _trunc(String raw, int maxLen) =>
      raw.length > maxLen ? raw.substring(0, maxLen) : raw;

  String _requireUserId() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('User must be signed in before accessing Firestore.');
    }
    return uid;
  }

  @override
  Stream<List<StudentRosterEntry>> observeDepartmentRoster(
    String departmentId,
  ) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection('student_roster')
        .where('departmentId', isEqualTo: departmentId)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(RosterAndImportDtos.rosterFromDoc).toList()
            ..sort((a, b) => a.studentNumber.compareTo(b.studentNumber));
          return items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'student_roster',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Stream<List<StudentRosterEntry>> observeAllRoster() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return db.collection('student_roster').snapshots().map((snap) {
      final items = snap.docs.map(RosterAndImportDtos.rosterFromDoc).toList()
        ..sort((a, b) => a.studentNumber.compareTo(b.studentNumber));
      return items;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'student_roster',
            auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<ImportBatchRecord>> observeImportBatches(String? departmentId) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    final Query<Map<String, dynamic>> query =
        (departmentId == null || departmentId.trim().isEmpty)
            ? db.collection('import_batches')
            : db
                .collection('import_batches')
                .where('departmentId', isEqualTo: departmentId);

    return query.snapshots().map((snap) {
      final items =
          snap.docs.map(RosterAndImportDtos.importBatchFromDoc).toList()
            ..sort((a, b) => b.createdAtMillis.compareTo(a.createdAtMillis));
      return items;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'import_batches',
            auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<AffiliationChangeRequest>> observeAffiliationChangeRequests(
    String? departmentId,
  ) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    final Query<Map<String, dynamic>> query =
        (departmentId == null || departmentId.trim().isEmpty)
            ? db.collection('affiliation_change_requests')
            : db
                .collection('affiliation_change_requests')
                .where('currentDepartmentId', isEqualTo: departmentId);

    return query.snapshots().map((snap) {
      final items = snap.docs
          .map(RosterAndImportDtos.affiliationRequestFromDoc)
          .toList()
        ..sort((a, b) => b.createdAtMillis.compareTo(a.createdAtMillis));
      return items;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(
          error,
          OperationType.list,
          'affiliation_change_requests',
          auth: auth,
        );
      }
      throw error;
    });
  }

  @override
  Stream<List<AffiliationChangeRequest>> observeMyAffiliationChangeRequests(
    String uid,
  ) {
    final currentUid = auth.currentUser?.uid;
    if (currentUid == null ||
        currentUid.isEmpty ||
        uid.trim().isEmpty ||
        currentUid != uid) {
      return Stream.value(const []);
    }
    return db
        .collection('affiliation_change_requests')
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
          final items = snap.docs
              .map(RosterAndImportDtos.affiliationRequestFromDoc)
              .toList()
            ..sort((a, b) => b.createdAtMillis.compareTo(a.createdAtMillis));
          return items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == currentUid) {
            handleFirestoreError(
              error,
              OperationType.list,
              'affiliation_change_requests',
              auth: auth,
            );
          }
          throw error;
        });
  }

  @override
  Future<RosterClaimOutcome> attemptRosterSelfBind({
    required AuthUserSession session,
    required String displayName,
    required String studentNumber,
    String? activationCode,
  }) async {
    final cleanNo = ImportSecurityHasher.normalizeDigits(studentNumber).trim();
    final cleanCode = (activationCode ?? '').trim();
    if (cleanNo.isEmpty) {
      return const RosterConflictBlocked('يرجى إدخال الرقم الجامعي أولًا.');
    }
    try {
      final uid = _requireUserId();
      if (uid != session.uid) {
        throw StateError('Signed-in user mismatch.');
      }
      final userRef = db.collection('users').doc(uid);
      final existingUserSnap = await userRef.get();
      final existingProfile =
          existingUserSnap.exists ? UserProfileDto.fromDoc(existingUserSnap) : null;

      if (existingProfile != null &&
          existingProfile.rosterBound &&
          existingProfile.studentNumber.trim().isNotEmpty &&
          existingProfile.studentNumber != cleanNo) {
        return RosterConflictBlocked(
          'هذا الحساب مرتبط مسبقًا برقم جامعي آخر (${existingProfile.studentNumber}). لتغيير الانتساب، قدّم طلب تعديل إداري.',
        );
      }

      if (cleanCode.isNotEmpty) {
        final serverClaim =
            await functionsClient?.claimStudentRosterEnrollment(
          studentNumber: cleanNo,
          activationCode: cleanCode,
          displayName:
              displayName.trim().isEmpty ? session.displayName : displayName,
        );
        if (serverClaim is FunctionsCallSuccess<ClaimRosterServerResult>) {
          final claimed = serverClaim.value;
          if (session.email.trim().isNotEmpty) {
            try {
              await userRef.collection('private').doc('contact').set({
                'email': session.email,
                'updatedAt': FieldValue.serverTimestamp(),
              });
            } catch (_) {}
          }
          final entry = StudentRosterEntry(
            studentNumber: cleanNo,
            fullName:
                displayName.trim().isEmpty ? session.displayName : displayName,
            collegeId: claimed.collegeId,
            departmentId: claimed.departmentId,
            majorId: claimed.majorId,
            groupId: claimed.groupId,
            academicYear: claimed.academicYear,
            boundUid: uid,
            verificationMethod: claimed.verificationMethod,
          );
          return RosterBoundSuccess(
            rosterEntry: entry,
            method: claimed.verificationMethod,
          );
        }
        if (serverClaim is FunctionsCallFailure<ClaimRosterServerResult>) {
          final code = (serverClaim.codeName ?? '').toUpperCase();
          if (const {
            'PERMISSION_DENIED',
            'ALREADY_EXISTS',
            'FAILED_PRECONDITION',
            'INVALID_ARGUMENT',
          }.contains(code)) {
            final msg = switch (code) {
              'ALREADY_EXISTS' =>
                'رمز التفعيل أو الرقم الجامعي مرتبط بحساب آخر مسبقًا.',
              'FAILED_PRECONDITION' =>
                'سجل الطالب غير نشط حاليًا. راجع إدارة القسم.',
              'PERMISSION_DENIED' =>
                'رمز التفعيل أو البريد الجامعي غير مطابق لسجل الكلية.',
              _ =>
                'بيانات التحقق غير صالحة. يرجى مراجعة الرقم الجامعي ورمز التفعيل.',
            };
            return RosterConflictBlocked(msg);
          }
        }

        // Atomic client fallback enforced by `firestore.rules` `getAfter(...)`.
        final ticketHash =
            ImportSecurityHasher.buildActivationTicketKey(cleanNo, cleanCode);
        final ticketRef =
            db.collection('student_activation_index').doc(ticketHash);
        DocumentSnapshot<Map<String, dynamic>>? ticketSnap;
        try {
          ticketSnap = await ticketRef.get();
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied') rethrow;
          ticketSnap = null;
        }
        if (ticketSnap != null && ticketSnap.exists) {
          final data = ticketSnap.data() ?? const <String, dynamic>{};
          final ticketStudentNo = (data['studentNumber'] as String?) ?? '';
          final used = data['used'] == true;
          final ticketBoundUid = (data['boundUid'] as String?) ?? '';
          if (used || ticketBoundUid.trim().isNotEmpty) {
            return const RosterConflictBlocked(
              'رمز التفعيل تم استخدامه مسبقًا أو السجل مرتبط بحساب آخر. تواصل مع رئيس القسم لاسترداد الحساب.',
            );
          }
          if (ticketStudentNo != cleanNo) {
            return const RosterConflictBlocked(
              'رمز التفعيل لا يطابق الرقم الجامعي المدخل.',
            );
          }
          final collegeId = (data['collegeId'] as String?) ?? '';
          final departmentId = (data['departmentId'] as String?) ?? '';
          final majorId = (data['majorId'] as String?) ?? '';
          final groupId = (data['groupId'] as String?) ?? '';
          final academicYear =
              AcademicYear.fromRaw(data['academicYear'] as String?);
          final resolvedName =
              displayName.trim().isEmpty ? session.displayName : displayName;

          final batch = db.batch();
          batch.update(ticketRef, {
            'used': true,
            'boundUid': uid,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          batch.update(db.collection('student_roster').doc(cleanNo), {
            'boundUid': uid,
            'verificationMethod':
                StudentVerificationMethod.activationCode.wireName,
            'lastClaimTicketHash': ticketHash,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          _applyUserBindWrite(
            batch: batch,
            userExists: existingUserSnap.exists,
            uid: uid,
            displayName: resolvedName,
            studentNumber: cleanNo,
            collegeId: collegeId,
            departmentId: departmentId,
            majorId: majorId,
            groupId: groupId,
            academicYear: academicYear,
            notificationsEnabled: existingProfile?.notificationsEnabled ?? true,
          );
          await batch.commit();

          if (session.email.trim().isNotEmpty) {
            await userRef.collection('private').doc('contact').set({
              'email': session.email,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
          final claimedSnap =
              await db.collection('student_roster').doc(cleanNo).get();
          final entry = claimedSnap.exists
              ? RosterAndImportDtos.rosterFromDoc(claimedSnap)
              : StudentRosterEntry(
                  studentNumber: cleanNo,
                  fullName: resolvedName,
                  collegeId: collegeId,
                  departmentId: departmentId,
                  majorId: majorId,
                  groupId: groupId,
                  academicYear: academicYear,
                  boundUid: uid,
                  verificationMethod: StudentVerificationMethod.activationCode,
                );
          return RosterBoundSuccess(
            rosterEntry: entry,
            method: StudentVerificationMethod.activationCode,
          );
        }
      }

      // Second factor: verified Google university email match
      final rosterRef = db.collection('student_roster').doc(cleanNo);
      DocumentSnapshot<Map<String, dynamic>> rosterSnap;
      try {
        rosterSnap = await rosterRef.get();
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') {
          return RosterPendingManualReview(
            reasonAr: cleanCode.isNotEmpty
                ? 'رمز التفعيل غير صالح أو البريد الجامعي غير مطابق لسجل الكلية؛ يمكنك إرسال الطلب لمراجعة رئيس القسم.'
                : 'تعذر المطابقة التلقائية بالبريد الجامعي؛ أدخل رمز التفعيل الصادر من القسم أو أرسل طلب مراجعة يدوية.',
          );
        }
        rethrow;
      }

      if (!rosterSnap.exists) {
        return const RosterPendingManualReview(
          reasonAr:
              'لم يُعثر على الرقم الجامعي في كشف القسم المستورد بعد؛ سيتم تسجيل طلبك للمراجعة اليدوية.',
        );
      }

      final entry = RosterAndImportDtos.rosterFromDoc(rosterSnap);
      if (!entry.active) {
        return const RosterConflictBlocked(
          'سجل الطالب مجمد أو غير نشط في كشف القسم.',
        );
      }
      if (entry.boundUid.trim().isNotEmpty && entry.boundUid != uid) {
        return const RosterConflictBlocked(
          'هذا الرقم الجامعي مرتبط مسبقًا بحساب آخر؛ تواصل مع رئيس القسم.',
        );
      }

      final resolvedName = displayName.trim().isNotEmpty
          ? displayName.trim()
          : (entry.fullName.trim().isNotEmpty
              ? entry.fullName
              : session.displayName);
      final batch = db.batch();
      if (entry.boundUid != uid) {
        batch.update(rosterRef, {
          'boundUid': uid,
          'verificationMethod': StudentVerificationMethod.emailMatch.wireName,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      _applyUserBindWrite(
        batch: batch,
        userExists: existingUserSnap.exists,
        uid: uid,
        displayName: resolvedName,
        studentNumber: entry.studentNumber,
        collegeId: entry.collegeId,
        departmentId: entry.departmentId,
        majorId: entry.majorId,
        groupId: entry.groupId,
        academicYear: entry.academicYear,
        notificationsEnabled: existingProfile?.notificationsEnabled ?? true,
      );
      await batch.commit();

      if (session.email.trim().isNotEmpty) {
        await userRef.collection('private').doc('contact').set({
          'email': session.email,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      return RosterBoundSuccess(
        rosterEntry: entry.copyWith(
          boundUid: uid,
          verificationMethod: StudentVerificationMethod.emailMatch,
        ),
        method: StudentVerificationMethod.emailMatch,
      );
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.write,
        'student_roster/$cleanNo',
        auth: auth,
      );
      rethrow;
    }
  }

  void _applyUserBindWrite({
    required WriteBatch batch,
    required bool userExists,
    required String uid,
    required String displayName,
    required String studentNumber,
    required String collegeId,
    required String departmentId,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required bool notificationsEnabled,
  }) {
    final userRef = db.collection('users').doc(uid);
    if (!userExists) {
      batch.set(userRef, {
        'uid': uid,
        'displayName': displayName,
        'studentNumber': studentNumber,
        'role': UserRole.student.wireName,
        'verificationStatus': VerificationStatus.approved.wireName,
        'collegeId': collegeId,
        'departmentId': departmentId,
        'majorId': majorId,
        'groupId': groupId,
        'academicYear': academicYear.wireName,
        'assignedDepartmentIds': const <String>[],
        'canManageDepartmentHeads': false,
        'rosterBound': true,
        'notificationsEnabled': notificationsEnabled,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      batch.update(userRef, {
        'displayName': displayName,
        'studentNumber': studentNumber,
        'collegeId': collegeId,
        'departmentId': departmentId,
        'majorId': majorId,
        'groupId': groupId,
        'academicYear': academicYear.wireName,
        'verificationStatus': VerificationStatus.approved.wireName,
        'rosterBound': true,
        'notificationsEnabled': notificationsEnabled,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  @override
  Future<BatchCommitOutcome> commitStudentRosterBatch({
    required List<StudentRosterEntry> entriesToUpsert,
    required Map<String, String> plainActivationCodesByStudentNumber,
    required String departmentId,
    required String fileName,
    required int totalRows,
    required int skippedCount,
    required int preFailedCount,
    required String actorUid,
    required String actorName,
    required String batchId,
  }) async {
    try {
      final uid = _requireUserId();
      if (uid != actorUid) {
        throw StateError('Actor UID mismatch.');
      }
      var savedCount = 0;
      var chunkFailedCount = 0;
      final failedDetails = <String>[];

      for (var i = 0; i < entriesToUpsert.length; i += 150) {
        final end = (i + 150) < entriesToUpsert.length
            ? (i + 150)
            : entriesToUpsert.length;
        final chunk = entriesToUpsert.sublist(i, end);
        final chunkNumber = (i ~/ 150) + 1;
        try {
          final batch = db.batch();
          for (final entry in chunk) {
            final rosterRef =
                db.collection('student_roster').doc(entry.studentNumber);
            batch.set(rosterRef, RosterAndImportDtos.rosterToMap(entry, batchId));

            final plainCode =
                plainActivationCodesByStudentNumber[entry.studentNumber];
            if (plainCode != null && plainCode.trim().isNotEmpty) {
              final ticketHash = ImportSecurityHasher.buildActivationTicketKey(
                entry.studentNumber,
                plainCode,
              );
              final ticketRef =
                  db.collection('student_activation_index').doc(ticketHash);
              batch.set(ticketRef, {
                'studentNumber': entry.studentNumber,
                'collegeId': entry.collegeId,
                'departmentId': entry.departmentId,
                'majorId': entry.majorId,
                'groupId': entry.groupId,
                'academicYear': entry.academicYear.wireName,
                'used': false,
                'boundUid': '',
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }
          }
          await batch.commit();
          savedCount += chunk.length;
        } catch (chunkErr) {
          chunkFailedCount += chunk.length;
          failedDetails.add('الحزمة $chunkNumber: $chunkErr');
        }
      }

      final totalFailed = preFailedCount + chunkFailedCount;
      final summary = failedDetails.isEmpty
          ? 'تم استيراد $savedCount سجل بنجاح (تخطي $skippedCount سجل مطابق).'
          : _trunc(failedDetails.join(' | '), 580);

      await db.collection('import_batches').doc(batchId).set({
        'importType': 'STUDENT_ROSTER',
        'departmentId': departmentId,
        'fileName': _trunc(fileName, 180),
        'totalRows': totalRows,
        'createdCount': savedCount,
        'updatedCount': 0,
        'skippedCount': skippedCount,
        'failedCount': totalFailed,
        'partialFailureSummary': _trunc(summary, 600),
        'uploadedByUid': uid,
        'uploadedByName': _trunc(actorName, 100),
        'createdAt': FieldValue.serverTimestamp(),
      });

      return BatchCommitOutcome(
        batchId: batchId,
        createdCount: savedCount,
        updatedCount: 0,
        skippedCount: skippedCount,
        failedCount: totalFailed,
        failedDetails: failedDetails,
      );
    } catch (e) {
      handleFirestoreError(e, OperationType.write, 'student_roster',
          auth: auth);
      rethrow;
    }
  }

  @override
  Future<void> recordScheduleImportBatch(ImportBatchRecord record) async {
    try {
      final uid = _requireUserId();
      if (uid != record.uploadedByUid) {
        throw StateError('Actor UID mismatch.');
      }
      final ref = record.id.trim().isEmpty
          ? db.collection('import_batches').doc()
          : db.collection('import_batches').doc(record.id);
      await ref.set({
        'importType': 'COURSE_SCHEDULE',
        'departmentId': record.departmentId,
        'fileName': _trunc(record.fileName, 180),
        'totalRows': record.totalRows,
        'createdCount': record.createdCount,
        'updatedCount': record.updatedCount,
        'skippedCount': record.skippedCount,
        'failedCount': record.failedCount,
        'partialFailureSummary': _trunc(record.partialFailureSummary, 600),
        'uploadedByUid': uid,
        'uploadedByName': _trunc(record.uploadedByName, 100),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      handleFirestoreError(e, OperationType.create, 'import_batches',
          auth: auth);
      rethrow;
    }
  }

  @override
  Future<String> submitAffiliationChangeRequest(
    AffiliationChangeRequest request,
  ) async {
    try {
      final uid = _requireUserId();
      if (uid != request.uid) {
        throw StateError('Refusing cross-user affiliation request.');
      }
      final ref = request.id.trim().isEmpty
          ? db.collection('affiliation_change_requests').doc()
          : db.collection('affiliation_change_requests').doc(request.id);
      await ref.set({
        'uid': uid,
        'studentName': _trunc(request.studentName, 100),
        'currentStudentNumber': _trunc(request.currentStudentNumber, 30),
        'currentDepartmentId': request.currentDepartmentId,
        'requestedStudentNumber': _trunc(request.requestedStudentNumber, 30),
        'requestedCollegeId': request.requestedCollegeId,
        'requestedDepartmentId': request.requestedDepartmentId,
        'requestedMajorId': request.requestedMajorId,
        'requestedGroupId': request.requestedGroupId,
        'requestedAcademicYear': request.requestedAcademicYear.wireName,
        'reason': _trunc(request.reason, 500),
        'status': AffiliationRequestStatus.pending.wireName,
        'reviewedByUid': '',
        'reviewNote': '',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.create,
        'affiliation_change_requests',
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> reviewAffiliationChangeRequest({
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
    required String reviewerUid,
    required String reviewNote,
  }) async {
    try {
      final uid = _requireUserId();
      if (uid != reviewerUid) {
        throw StateError('Reviewer UID mismatch.');
      }
      if (decision != AffiliationRequestStatus.approved &&
          decision != AffiliationRequestStatus.rejected) {
        throw ArgumentError('Decision must be APPROVED or REJECTED.');
      }
      final batch = db.batch();
      final reqRef = db.collection('affiliation_change_requests').doc(request.id);
      batch.update(reqRef, {
        'status': decision.wireName,
        'reviewedByUid': uid,
        'reviewNote': _trunc(reviewNote, 400),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (decision == AffiliationRequestStatus.approved) {
        final userRef = db.collection('users').doc(request.uid);
        final updates = <String, dynamic>{
          'verificationStatus': VerificationStatus.approved.wireName,
          'studentNumber': request.requestedStudentNumber,
          'majorId': request.requestedMajorId,
          'groupId': request.requestedGroupId,
          'academicYear': request.requestedAcademicYear.wireName,
          'rosterBound': true,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (request.requestedDepartmentId != request.currentDepartmentId) {
          updates['collegeId'] = request.requestedCollegeId;
          updates['departmentId'] = request.requestedDepartmentId;
        }
        batch.update(userRef, updates);
      }
      await batch.commit();
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.update,
        'affiliation_change_requests/${request.id}',
        auth: auth,
      );
      rethrow;
    }
  }
}
