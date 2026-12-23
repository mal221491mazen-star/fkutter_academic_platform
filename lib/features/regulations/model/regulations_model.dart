import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/audit/audit_model.dart';
import '../../../core/config/firestore_error_handler.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/storage/cloud_storage_model.dart';
import 'regulation_document.dart';

abstract final class RegulationDtos {
  static RegulationDocument fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];
    return RegulationDocument(
      id: doc.id,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      documentCode: (data['documentCode'] as String?) ?? '',
      scope: RegulationScope.fromRaw(data['scope'] as String?),
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      academicLevel: AcademicYear.fromRaw(data['academicLevel'] as String?),
      versionLabel: (data['versionLabel'] as String?) ?? '',
      fileName: (data['fileName'] as String?) ?? '',
      fileSizeBytes: (data['fileSizeBytes'] as num?)?.toInt() ?? 0,
      pdfUrl: (data['pdfUrl'] as String?) ?? '',
      articleHighlights: (data['articleHighlights'] as String?) ?? '',
      active: (data['active'] as bool?) ?? true,
      createdByUid: (data['createdByUid'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
      updatedAtMillis:
          updatedAt is Timestamp ? updatedAt.millisecondsSinceEpoch : 0,
    );
  }

  static Map<String, dynamic> toCreateMap(RegulationDocument doc) => {
        'title': doc.title,
        'description': doc.description,
        'documentCode': doc.documentCode,
        'scope': doc.scope.wireName,
        'collegeId': doc.collegeId,
        'departmentId':
            doc.scope == RegulationScope.university ? '' : doc.departmentId,
        'academicLevel': doc.academicLevel.wireName,
        'versionLabel': doc.versionLabel,
        'fileName': doc.fileName,
        'fileSizeBytes': doc.fileSizeBytes,
        'pdfUrl': doc.pdfUrl,
        'articleHighlights': doc.articleHighlights,
        'active': doc.active,
        'createdByUid': doc.createdByUid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Map<String, dynamic> toUpdateMap(RegulationDocument doc) => {
        'title': doc.title,
        'description': doc.description,
        'documentCode': doc.documentCode,
        'scope': doc.scope.wireName,
        'collegeId': doc.collegeId,
        'departmentId':
            doc.scope == RegulationScope.university ? '' : doc.departmentId,
        'academicLevel': doc.academicLevel.wireName,
        'versionLabel': doc.versionLabel,
        'fileName': doc.fileName,
        'fileSizeBytes': doc.fileSizeBytes,
        'pdfUrl': doc.pdfUrl,
        'articleHighlights': doc.articleHighlights,
        'active': doc.active,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

abstract interface class RegulationsModel {
  Stream<List<RegulationDocument>> observeRegulationsForStudent(
    String departmentId,
  );
  Stream<List<RegulationDocument>> observeRegulationsForDepartmentHead(
    List<String> assignedDepartmentIds,
  );
  Stream<List<RegulationDocument>> observeAllRegulations();

  Future<String> saveRegulationWithPolicy({
    required UserProfile actor,
    String? existingId,
    required String title,
    required String description,
    required String documentCode,
    required RegulationScope scope,
    required String collegeId,
    required String departmentId,
    required AcademicYear academicLevel,
    required String versionLabel,
    required String fileName,
    required int fileSizeBytes,
    required String pdfUrl,
    required String articleHighlights,
    void Function(UploadProgressState)? onUploadProgress,
  });

  Future<void> deleteRegulation({
    required UserProfile actor,
    required RegulationDocument regulation,
  });

  Future<void> recordRegulationOpened({
    required UserProfile actor,
    required RegulationDocument regulation,
    String actionType = 'OPEN_PDF',
  });
}

class FirestoreRegulationsModel implements RegulationsModel {
  FirestoreRegulationsModel({
    required this.db,
    required this.auditModel,
    required this.cloudStorageModel,
    FirebaseAuth? auth,
  }) : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final AuditModel auditModel;
  final CloudStorageModel cloudStorageModel;
  final FirebaseAuth auth;

  String _requireUserId() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError(
        'User must be signed in with Google before accessing Firestore.',
      );
    }
    return uid;
  }

  static int _sortRegs(RegulationDocument a, RegulationDocument b) {
    final levelCmp = a.academicLevel.index.compareTo(b.academicLevel.index);
    if (levelCmp != 0) return levelCmp;
    final scopeCmp = a.scope.index.compareTo(b.scope.index);
    if (scopeCmp != 0) return scopeCmp;
    return a.title.compareTo(b.title);
  }

  @override
  Stream<List<RegulationDocument>> observeRegulationsForStudent(
    String departmentId,
  ) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection('regulations')
        .where('active', isEqualTo: true)
        .where('departmentId', whereIn: ['', departmentId])
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(RegulationDtos.fromDoc).toList()
            ..sort(_sortRegs);
          return items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'regulations',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Stream<List<RegulationDocument>> observeRegulationsForDepartmentHead(
    List<String> assignedDepartmentIds,
  ) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);

    final controller = StreamController<List<RegulationDocument>>();
    List<RegulationDocument> uniRegs = const [];
    List<RegulationDocument> deptRegs = const [];
    var hasUni = false;
    var hasDept = false;

    void emit() {
      if (controller.isClosed || (!hasUni && !hasDept)) return;
      final seen = <String>{};
      final combined = <RegulationDocument>[];
      for (final r in [...uniRegs, ...deptRegs]) {
        if (seen.add(r.id)) combined.add(r);
      }
      combined.sort(_sortRegs);
      controller.add(combined);
    }

    final uniSub = db
        .collection('regulations')
        .where('active', isEqualTo: true)
        .where('departmentId', isEqualTo: '')
        .snapshots()
        .listen(
      (snap) {
        uniRegs = snap.docs.map(RegulationDtos.fromDoc).toList();
        hasUni = true;
        emit();
      },
      onError: (Object error) {
        if (auth.currentUser?.uid == uid) {
          handleFirestoreError(error, OperationType.list, 'regulations',
              auth: auth);
        }
        if (!controller.isClosed) controller.addError(error);
      },
    );

    final deptIds =
        assignedDepartmentIds.where((d) => d.trim().isNotEmpty).take(10).toList();
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? deptSub;
    if (deptIds.isEmpty) {
      hasDept = true;
    } else {
      deptSub = db
          .collection('regulations')
          .where('active', isEqualTo: true)
          .where('departmentId', whereIn: deptIds)
          .snapshots()
          .listen(
        (snap) {
          deptRegs = snap.docs.map(RegulationDtos.fromDoc).toList();
          hasDept = true;
          emit();
        },
        onError: (Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'regulations',
                auth: auth);
          }
          if (!controller.isClosed) controller.addError(error);
        },
      );
    }

    controller.onCancel = () async {
      await uniSub.cancel();
      await deptSub?.cancel();
    };
    return controller.stream;
  }

  @override
  Stream<List<RegulationDocument>> observeAllRegulations() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return db
        .collection('regulations')
        .where('active', isEqualTo: true)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(RegulationDtos.fromDoc).toList()
            ..sort(_sortRegs);
          return items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'regulations',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Future<String> saveRegulationWithPolicy({
    required UserProfile actor,
    String? existingId,
    required String title,
    required String description,
    required String documentCode,
    required RegulationScope scope,
    required String collegeId,
    required String departmentId,
    required AcademicYear academicLevel,
    required String versionLabel,
    required String fileName,
    required int fileSizeBytes,
    required String pdfUrl,
    required String articleHighlights,
    void Function(UploadProgressState)? onUploadProgress,
  }) async {
    if (scope == RegulationScope.university && !actor.isSystemAdmin) {
      throw StateError('نشر لوائح الجامعة متاح لمشرف النظام فقط.');
    }
    if (scope == RegulationScope.department &&
        !actor.canManageDepartmentContentIn(departmentId)) {
      throw StateError('ليست لديك صلاحية إدارة لوائح هذا القسم.');
    }
    final cleanTitle = title.trim();
    final cleanDesc = description.trim();
    final cleanCode = documentCode.trim().toUpperCase();
    final trimmedUrl = pdfUrl.trim();
    final cleanHighlights = articleHighlights.trim();

    if (cleanTitle.length < 3 || cleanTitle.length > 180) {
      throw ArgumentError('يرجى إدخال عنوان واضح للائحة (3 أحرف على الأقل).');
    }
    if (cleanDesc.length < 5 || cleanDesc.length > 600) {
      throw ArgumentError('يرجى إدخال وصف موجز للائحة (5 أحرف على الأقل).');
    }
    if (cleanCode.isEmpty) {
      throw ArgumentError('يرجى إدخال رمز الوثيقة (مثال: REG-CS-01).');
    }
    if (trimmedUrl.isEmpty && cleanHighlights.length < 10) {
      throw ArgumentError(
        'يرجى إرفاق ملف/رابط PDF أو كتابة بنود اللائحة (10 أحرف على الأقل).',
      );
    }

    final uid = _requireUserId();
    final isNew = existingId == null || existingId.trim().isEmpty;
    final targetId = isNew ? db.collection('regulations').doc().id : existingId;
    final targetDept = scope == RegulationScope.university ? '' : departmentId;

    var finalUrl = trimmedUrl;
    var finalSize = fileSizeBytes;
    var finalName =
        fileName.trim().isEmpty ? '${cleanCode.toLowerCase()}.pdf' : fileName;

    final isLocalPdf = trimmedUrl.isNotEmpty &&
        !trimmedUrl.toLowerCase().startsWith('https://') &&
        !trimmedUrl.toLowerCase().startsWith('gs://');
    if (isLocalPdf) {
      onUploadProgress?.call(
        UploadProgressState(
          isUploading: true,
          progress: 0,
          statusLabel: 'جارٍ رفع ملف اللائحة ($finalName)...',
          totalFiles: 1,
        ),
      );
      final filePath = trimmedUrl.startsWith('file://')
          ? Uri.parse(trimmedUrl).toFilePath()
          : trimmedUrl;
      final uploaded = await cloudStorageModel.uploadRegulationPdf(
        localFile: File(filePath),
        scope: scope,
        departmentId: targetDept,
        regulationId: targetId,
        originalFileName: finalName,
        onProgress: (p) {
          onUploadProgress?.call(
            UploadProgressState(
              isUploading: true,
              progress: p,
              statusLabel: 'جارٍ رفع ملف اللائحة ($finalName)...',
              totalFiles: 1,
            ),
          );
        },
      );
      finalUrl = uploaded.downloadUrl;
      finalSize = uploaded.sizeBytes;
      finalName = uploaded.sanitizedFileName;
    }

    final doc = RegulationDocument(
      id: targetId,
      title: cleanTitle,
      description: cleanDesc,
      documentCode: cleanCode,
      scope: scope,
      collegeId: scope == RegulationScope.university ? '' : collegeId,
      departmentId: targetDept,
      academicLevel: academicLevel,
      versionLabel: versionLabel.trim().isEmpty ? 'v1.0' : versionLabel.trim(),
      fileName: finalName,
      fileSizeBytes: finalSize,
      pdfUrl: finalUrl,
      articleHighlights: cleanHighlights,
      active: true,
      createdByUid: uid,
    );

    final ref = db.collection('regulations').doc(targetId);
    if (isNew) {
      await ref.set(RegulationDtos.toCreateMap(doc));
    } else {
      await ref.update(RegulationDtos.toUpdateMap(doc));
    }

    await auditModel.recordLog(
      action: isNew ? 'REGULATION_CREATED' : 'REGULATION_UPDATED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: targetDept.isEmpty ? 'SYSTEM' : targetDept,
      targetType: 'REGULATION',
      targetId: targetId,
      summary: '${isNew ? "إضافة" : "تحديث"} لائحة: $cleanTitle ($cleanCode)',
      scope: scope.wireName,
    );
    return targetId;
  }

  @override
  Future<void> deleteRegulation({
    required UserProfile actor,
    required RegulationDocument regulation,
  }) async {
    final allowed = regulation.scope == RegulationScope.university
        ? actor.isSystemAdmin
        : actor.canManageDepartmentContentIn(regulation.departmentId);
    if (!allowed) {
      throw StateError('ليست لديك صلاحية حذف هذه اللائحة.');
    }
    await db.collection('regulations').doc(regulation.id).update({
      'active': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await auditModel.recordLog(
      action: 'REGULATION_DELETED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId:
          regulation.departmentId.trim().isEmpty ? 'SYSTEM' : regulation.departmentId,
      targetType: 'REGULATION',
      targetId: regulation.id,
      summary: 'حذف/أرشفة لائحة: ${regulation.title}',
      scope: regulation.scope.wireName,
    );
  }

  @override
  Future<void> recordRegulationOpened({
    required UserProfile actor,
    required RegulationDocument regulation,
    String actionType = 'OPEN_PDF',
  }) async {
    try {
      await auditModel.recordLog(
        action: 'REGULATION_$actionType',
        actorUid: actor.uid,
        actorName: actor.displayName,
        departmentId: regulation.departmentId.trim().isEmpty
            ? 'SYSTEM'
            : regulation.departmentId,
        targetType: 'REGULATION',
        targetId: regulation.id,
        summary: '$actionType: ${regulation.title} (${regulation.documentCode})',
        scope: regulation.scope.wireName,
      );
    } catch (_) {}
  }
}
