import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../model/academic_post.dart';
import 'offline_cache_registry.dart';
import 'storage_path_resolver.dart';

/// Downloads, caches, and opens post/task attachments locally.
/// Ported from Kotlin `core/storage/AttachmentFileManager.kt`.
abstract final class AttachmentFileManager {
  static Future<File> ensureLocalAttachmentFile(
    PostAttachment attachment, {
    FirebaseStorage? storage,
  }) async {
    final ref = attachment.urlOrReference.trim();
    final cacheDir = await getApplicationCacheDirectory();
    final targetFile = OfflineCacheRegistry.attachmentCacheFile(
      cacheRootDir: cacheDir,
      fileName: attachment.fileName,
      mimeType: attachment.mimeType,
      urlOrReference: ref,
    );
    await targetFile.parent.create(recursive: true);

    try {
      if (StoragePathResolver.isFirebaseStorageUrl(ref)) {
        final fbStorage = storage ?? FirebaseStorage.instance;
        await fbStorage.refFromURL(ref).writeToFile(targetFile);
      } else if (ref.toLowerCase().startsWith('https://')) {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 20);
        try {
          final request = await client.getUrl(Uri.parse(ref));
          final response = await request.close();
          if (response.statusCode < 200 || response.statusCode >= 300) {
            throw StateError(
              'فشل تنزيل المرفق من الخادم (HTTP ${response.statusCode}).',
            );
          }
          final sink = targetFile.openWrite();
          await response.pipe(sink);
        } finally {
          client.close();
        }
      } else {
        throw StateError('لا يوجد مسار تنزيل صالح لهذا المرفق.');
      }
      return targetFile;
    } catch (_) {
      if (OfflineCacheRegistry.isCachedNonEmpty(targetFile)) {
        return targetFile;
      }
      rethrow;
    }
  }

  static Future<String?> openFile(File file, {String? mimeType}) async {
    final result = await OpenFilex.open(
      file.path,
      type: (mimeType != null && mimeType.trim().isNotEmpty)
          ? mimeType.trim()
          : null,
    );
    if (result.type != ResultType.done) {
      return 'لا يوجد تطبيق مثبت لفتح هذا النوع من الملفات (${file.uri.pathSegments.last}).';
    }
    return null;
  }
}
