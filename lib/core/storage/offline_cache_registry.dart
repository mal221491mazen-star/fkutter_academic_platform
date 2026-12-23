import 'dart:io';

import 'storage_path_resolver.dart';

/// Deterministic local cache paths for downloaded regulations and attachments.
/// Ported from Kotlin `core/storage/OfflineCacheRegistry.kt`.
abstract final class OfflineCacheRegistry {
  static const String regulationsSubdir = 'regulations';
  static const String attachmentsSubdir = 'attachments';

  static String sanitizeRegulationFileName(String raw, String fallbackCode) {
    final trimmed = raw.trim();
    final seed =
        trimmed.isEmpty ? '${fallbackCode.toLowerCase()}.pdf' : trimmed;
    final base = seed.replaceAll(RegExp(r'[^a-zA-Z0-9._\-]'), '_');
    return base.toLowerCase().endsWith('.pdf') ? base : '$base.pdf';
  }

  static File regulationCacheFile({
    required Directory cacheRootDir,
    required String regulationId,
    required String fileName,
    required String documentCode,
  }) {
    final safeName = sanitizeRegulationFileName(fileName, documentCode);
    return File(
      '${cacheRootDir.path}${Platform.pathSeparator}$regulationsSubdir${Platform.pathSeparator}${regulationId}_$safeName',
    );
  }

  static File attachmentCacheFile({
    required Directory cacheRootDir,
    required String fileName,
    required String mimeType,
    required String urlOrReference,
  }) {
    final ref = urlOrReference.trim();
    // Deterministic 32-bit FNV-1a hex seed across Dart runtimes
    final seed = _stableHexSeed(ref);
    final safeName = StoragePathResolver.sanitizeAttachmentFileName(
      rawFileName: fileName,
      mimeType: mimeType,
      uniqueSeed: seed,
    );
    return File(
      '${cacheRootDir.path}${Platform.pathSeparator}$attachmentsSubdir${Platform.pathSeparator}$safeName',
    );
  }

  static String _stableHexSeed(String input) {
    var hash = 0x811C9DC5;
    for (final code in input.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16);
  }

  static bool isCachedNonEmpty(File file) {
    return file.existsSync() && file.lengthSync() > 0;
  }

  static bool isRegulationCached({
    required Directory cacheRootDir,
    required String regulationId,
    required String fileName,
    required String documentCode,
  }) {
    return isCachedNonEmpty(
      regulationCacheFile(
        cacheRootDir: cacheRootDir,
        regulationId: regulationId,
        fileName: fileName,
        documentCode: documentCode,
      ),
    );
  }

  static bool isAttachmentCached({
    required Directory cacheRootDir,
    required String fileName,
    required String mimeType,
    required String urlOrReference,
  }) {
    if (urlOrReference.trim().isEmpty) return false;
    return isCachedNonEmpty(
      attachmentCacheFile(
        cacheRootDir: cacheRootDir,
        fileName: fileName,
        mimeType: mimeType,
        urlOrReference: urlOrReference,
      ),
    );
  }
}
