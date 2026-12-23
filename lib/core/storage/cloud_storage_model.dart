import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

import '../model/academic_enums.dart';
import '../model/academic_post.dart';
import '../model/batch_commit_models.dart';
import 'storage_path_resolver.dart';

abstract interface class CloudStorageModel {
  Future<UploadedFileResult> uploadRegulationPdf({
    required File localFile,
    required RegulationScope scope,
    required String departmentId,
    required String regulationId,
    required String originalFileName,
    void Function(double progress)? onProgress,
  });

  Future<UploadedFileResult> uploadPostAttachment({
    required File localFile,
    required AcademicPostScope scope,
    required String departmentId,
    required String postId,
    required String originalFileName,
    required String mimeType,
    void Function(double progress)? onProgress,
  });

  Future<UploadedFileResult> uploadTaskAttachment({
    required File localFile,
    required String departmentId,
    required String taskId,
    required String originalFileName,
    required String mimeType,
    void Function(double progress)? onProgress,
  });

  Future<File> downloadStorageFile({
    required String urlOrReference,
    required File destinationFile,
    void Function(double progress)? onProgress,
  });

  bool isFirebaseStorageUrl(String urlOrRef);
}

class FirebaseCloudStorageModel implements CloudStorageModel {
  FirebaseCloudStorageModel({FirebaseStorage? storage})
      : storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage storage;

  static const String _mimePdf = 'application/pdf';
  static const int _maxRegulationPdfBytes = 20 * 1024 * 1024;
  static int _seedCounter = 0;

  String _nextSeed() {
    _seedCounter++;
    final millis = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final raw = '${millis}_$_seedCounter';
    return raw.length > 8 ? raw.substring(raw.length - 8) : raw;
  }

  @override
  Future<UploadedFileResult> uploadRegulationPdf({
    required File localFile,
    required RegulationScope scope,
    required String departmentId,
    required String regulationId,
    required String originalFileName,
    void Function(double progress)? onProgress,
  }) async {
    try {
      if (!originalFileName.toLowerCase().endsWith('.pdf')) {
        throw ArgumentError('ملف اللائحة يجب أن يكون بصيغة PDF فقط.');
      }
      final fileSize = await localFile.length();
      if (fileSize > _maxRegulationPdfBytes) {
        throw ArgumentError(
          'حجم ملف PDF يتجاوز الحد الأقصى المسموح (20 م.ب).',
        );
      }
      final safeName =
          StoragePathResolver.sanitizePdfFileName(originalFileName, _nextSeed());
      final storagePath = StoragePathResolver.regulationStoragePath(
        scope: scope,
        departmentId: departmentId,
        regulationId: regulationId,
        sanitizedFileName: safeName,
      );
      return await _uploadFileToPath(
        localFile: localFile,
        storagePath: storagePath,
        sanitizedFileName: safeName,
        mimeType: _mimePdf,
        knownSizeBytes: fileSize,
        onProgress: onProgress,
      );
    } on FirebaseException catch (e) {
      throw _mapStorageError(e, isUpload: true);
    }
  }

  @override
  Future<UploadedFileResult> uploadPostAttachment({
    required File localFile,
    required AcademicPostScope scope,
    required String departmentId,
    required String postId,
    required String originalFileName,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final resolvedMime =
          mimeType.trim().isEmpty ? 'application/octet-stream' : mimeType;
      if (!AcademicPost.allowedMimeTypes.contains(resolvedMime) &&
          !resolvedMime.startsWith('image/')) {
        throw ArgumentError('نوع الملف ($originalFileName) غير مسموح به.');
      }
      final fileSize = await localFile.length();
      if (fileSize > AcademicPost.maxAttachmentSizeBytes) {
        throw ArgumentError(
          'حجم الملف ($originalFileName) يتجاوز 10 ميجابايت المسموح بها.',
        );
      }
      final safeName = StoragePathResolver.sanitizeAttachmentFileName(
        rawFileName: originalFileName,
        mimeType: resolvedMime,
        uniqueSeed: _nextSeed(),
      );
      final storagePath = StoragePathResolver.postAttachmentStoragePath(
        scope: scope,
        departmentId: departmentId,
        postId: postId,
        sanitizedFileName: safeName,
      );
      return await _uploadFileToPath(
        localFile: localFile,
        storagePath: storagePath,
        sanitizedFileName: safeName,
        mimeType: resolvedMime,
        knownSizeBytes: fileSize,
        onProgress: onProgress,
      );
    } on FirebaseException catch (e) {
      throw _mapStorageError(e, isUpload: true);
    }
  }

  @override
  Future<UploadedFileResult> uploadTaskAttachment({
    required File localFile,
    required String departmentId,
    required String taskId,
    required String originalFileName,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final resolvedMime =
          mimeType.trim().isEmpty ? 'application/octet-stream' : mimeType;
      if (!AcademicPost.allowedMimeTypes.contains(resolvedMime) &&
          !resolvedMime.startsWith('image/')) {
        throw ArgumentError('نوع الملف ($originalFileName) غير مسموح به.');
      }
      final fileSize = await localFile.length();
      if (fileSize > AcademicPost.maxAttachmentSizeBytes) {
        throw ArgumentError(
          'حجم الملف ($originalFileName) يتجاوز 10 ميجابايت المسموح بها.',
        );
      }
      final safeName = StoragePathResolver.sanitizeAttachmentFileName(
        rawFileName: originalFileName,
        mimeType: resolvedMime,
        uniqueSeed: _nextSeed(),
      );
      final storagePath = StoragePathResolver.taskAttachmentStoragePath(
        departmentId: departmentId,
        taskId: taskId,
        sanitizedFileName: safeName,
      );
      return await _uploadFileToPath(
        localFile: localFile,
        storagePath: storagePath,
        sanitizedFileName: safeName,
        mimeType: resolvedMime,
        knownSizeBytes: fileSize,
        onProgress: onProgress,
      );
    } on FirebaseException catch (e) {
      throw _mapStorageError(e, isUpload: true);
    }
  }

  @override
  Future<File> downloadStorageFile({
    required String urlOrReference,
    required File destinationFile,
    void Function(double progress)? onProgress,
  }) async {
    try {
      await destinationFile.parent.create(recursive: true);
      final ref = storage.refFromURL(urlOrReference.trim());
      final task = ref.writeToFile(destinationFile);
      final sub = task.snapshotEvents.listen((snap) {
        if (snap.totalBytes > 0) {
          onProgress?.call(
            (snap.bytesTransferred / snap.totalBytes).clamp(0.0, 1.0),
          );
        }
      });
      await task;
      await sub.cancel();
      onProgress?.call(1.0);
      return destinationFile;
    } on FirebaseException catch (e) {
      throw _mapStorageError(e, isUpload: false);
    }
  }

  @override
  bool isFirebaseStorageUrl(String urlOrRef) =>
      StoragePathResolver.isFirebaseStorageUrl(urlOrRef);

  Future<UploadedFileResult> _uploadFileToPath({
    required File localFile,
    required String storagePath,
    required String sanitizedFileName,
    required String mimeType,
    required int knownSizeBytes,
    void Function(double progress)? onProgress,
  }) async {
    final ref = storage.ref().child(storagePath);
    final task = ref.putFile(
      localFile,
      SettableMetadata(contentType: mimeType),
    );
    final sub = task.snapshotEvents.listen((snap) {
      if (snap.totalBytes > 0) {
        onProgress?.call(
          (snap.bytesTransferred / snap.totalBytes).clamp(0.0, 0.96),
        );
      }
    });
    final snap = await task;
    await sub.cancel();
    final finalSize = snap.totalBytes > 0 ? snap.totalBytes : knownSizeBytes;
    final downloadUrl = await ref.getDownloadURL();
    onProgress?.call(1.0);
    return UploadedFileResult(
      storagePath: storagePath,
      downloadUrl: downloadUrl,
      sanitizedFileName: sanitizedFileName,
      sizeBytes: finalSize,
      mimeType: mimeType,
    );
  }

  Exception _mapStorageError(FirebaseException error, {required bool isUpload}) {
    final message = switch (error.code) {
      'unauthenticated' || 'unauthorized' => isUpload
          ? 'ليست لديك صلاحية رفع الملفات إلى هذا المسار السحابي.'
          : 'ليست لديك صلاحية تنزيل هذا الملف من التخزين السحابي.',
      'object-not-found' => 'الملف غير موجود في التخزين السحابي.',
      'quota-exceeded' => 'تم تجاوز الحصة التخزينية المسموحة في السحابة.',
      'retry-limit-exceeded' =>
        'انتهت مهلة الاتصال بالتخزين السحابي؛ يرجى التحقق من الشبكة والمحاولة مجددًا.',
      'canceled' => 'تم إلغاء العملية.',
      _ => error.message ??
          (isUpload
              ? 'تعذر رفع الملف إلى التخزين السحابي.'
              : 'تعذر تنزيل الملف من التخزين السحابي.'),
    };
    return StateError(message) as Exception;
  }
}
