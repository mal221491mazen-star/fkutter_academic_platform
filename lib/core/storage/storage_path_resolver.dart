import '../model/academic_enums.dart';

/// Deterministic Firebase Storage paths matching `storage.rules`.
/// Ported from Kotlin `core/storage/StoragePathResolver.kt`.
abstract final class StoragePathResolver {
  static final RegExp _validIdRegex = RegExp(r'^[a-zA-Z0-9_\-]{1,128}$');
  static final RegExp _validPdfNameRegex =
      RegExp(r'^[a-zA-Z0-9._\-]{1,176}\.[pP][dD][fF]$');
  static final RegExp _validAttachmentNameRegex =
      RegExp(r'^[a-zA-Z0-9._\-]{3,180}$');
  static final RegExp _firebaseStorageAppHostRegex = RegExp(
    r'^https://[^/]+\.firebasestorage\.app(/|\?|$)',
    caseSensitive: false,
  );

  static bool isValidStorageId(String id) => _validIdRegex.hasMatch(id);

  static String sanitizePdfFileName(String rawFileName, String uniqueSeed) {
    final withoutExt =
        rawFileName.trim().replaceAll(RegExp(r'\.[pP][dD][fF]$'), '');
    final rawStem = withoutExt
        .replaceAll(RegExp(r'[^a-zA-Z0-9._\-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^[_\.\-]+|[_\.\-]+$'), '');
    final asciiStem = rawStem.isEmpty ? 'reg' : rawStem;
    final cleanSeed = _sanitizeSeed(uniqueSeed);
    final suffix = '_$cleanSeed.pdf';
    final maxStemLen = (180 - suffix.length) < 1 ? 1 : (180 - suffix.length);
    final stemPart =
        asciiStem.length > maxStemLen ? asciiStem.substring(0, maxStemLen) : asciiStem;
    final finalName = '$stemPart$suffix';
    if (!_validPdfNameRegex.hasMatch(finalName) ||
        finalName.length < 5 ||
        finalName.length > 180) {
      throw ArgumentError('Invalid sanitized PDF file name: $finalName');
    }
    return finalName;
  }

  static String sanitizeAttachmentFileName({
    required String rawFileName,
    required String mimeType,
    required String uniqueSeed,
  }) {
    final trimmed = rawFileName.trim();
    final lastDot = trimmed.lastIndexOf('.');
    final rawExt = (lastDot >= 1 && lastDot < trimmed.length - 1)
        ? trimmed
            .substring(lastDot + 1)
            .toLowerCase()
            .replaceAll(RegExp(r'[^a-z0-9]'), '')
        : '';
    final ext = (rawExt.isNotEmpty && rawExt.length <= 8)
        ? rawExt
        : _extensionForMimeType(mimeType);
    final rawStem = lastDot > 0 ? trimmed.substring(0, lastDot) : trimmed;
    final cleanedStem = rawStem
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^[_\.\-]+|[_\.\-]+$'), '');
    final asciiStem = cleanedStem.isEmpty ? 'att' : cleanedStem;
    final cleanSeed = _sanitizeSeed(uniqueSeed);
    final suffix = '_$cleanSeed.$ext';
    final maxStemLen = (180 - suffix.length) < 1 ? 1 : (180 - suffix.length);
    final stemPart =
        asciiStem.length > maxStemLen ? asciiStem.substring(0, maxStemLen) : asciiStem;
    final finalName = '$stemPart$suffix';
    if (!_validAttachmentNameRegex.hasMatch(finalName)) {
      throw ArgumentError('Invalid sanitized attachment file name: $finalName');
    }
    return finalName;
  }

  static String regulationStoragePath({
    required RegulationScope scope,
    required String departmentId,
    required String regulationId,
    required String sanitizedFileName,
  }) {
    if (!_validIdRegex.hasMatch(regulationId)) {
      throw ArgumentError(
        'Invalid regulationId for storage path: $regulationId',
      );
    }
    if (!_validPdfNameRegex.hasMatch(sanitizedFileName) ||
        sanitizedFileName.length < 5 ||
        sanitizedFileName.length > 180) {
      throw ArgumentError(
        'Invalid regulation PDF filename for storage path: $sanitizedFileName',
      );
    }
    return switch (scope) {
      RegulationScope.university =>
        'regulations/university/$regulationId/$sanitizedFileName',
      RegulationScope.department => () {
          if (!_validIdRegex.hasMatch(departmentId)) {
            throw ArgumentError(
              'Invalid departmentId for regulation storage path: $departmentId',
            );
          }
          return 'regulations/departments/$departmentId/$regulationId/$sanitizedFileName';
        }(),
    };
  }

  static String postAttachmentStoragePath({
    required AcademicPostScope scope,
    required String departmentId,
    required String postId,
    required String sanitizedFileName,
  }) {
    if (!_validIdRegex.hasMatch(postId)) {
      throw ArgumentError('Invalid postId for storage path: $postId');
    }
    if (!_validAttachmentNameRegex.hasMatch(sanitizedFileName)) {
      throw ArgumentError(
        'Invalid attachment filename for storage path: $sanitizedFileName',
      );
    }
    return switch (scope) {
      AcademicPostScope.university =>
        'posts/university/$postId/$sanitizedFileName',
      AcademicPostScope.department => () {
          if (!_validIdRegex.hasMatch(departmentId)) {
            throw ArgumentError(
              'Invalid departmentId for post storage path: $departmentId',
            );
          }
          return 'posts/$departmentId/$postId/$sanitizedFileName';
        }(),
    };
  }

  static String taskAttachmentStoragePath({
    required String departmentId,
    required String taskId,
    required String sanitizedFileName,
  }) {
    if (!_validIdRegex.hasMatch(departmentId)) {
      throw ArgumentError(
        'Invalid departmentId for task storage path: $departmentId',
      );
    }
    if (!_validIdRegex.hasMatch(taskId)) {
      throw ArgumentError('Invalid taskId for storage path: $taskId');
    }
    if (!_validAttachmentNameRegex.hasMatch(sanitizedFileName)) {
      throw ArgumentError(
        'Invalid attachment filename for storage path: $sanitizedFileName',
      );
    }
    return 'tasks/$departmentId/$taskId/$sanitizedFileName';
  }

  static bool isFirebaseStorageUrl(String urlOrRef) {
    final trimmed = urlOrRef.trim();
    if (trimmed.isEmpty) return false;
    final lower = trimmed.toLowerCase();
    return lower.startsWith('gs://') ||
        lower.startsWith('https://firebasestorage.googleapis.com/') ||
        _firebaseStorageAppHostRegex.hasMatch(trimmed);
  }

  static String _sanitizeSeed(String seed) {
    final clean = seed
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '')
        .replaceAll(RegExp(r'^[_-]+|[_-]+$'), '');
    final truncated = clean.length > 24 ? clean.substring(0, 24) : clean;
    return truncated.isEmpty ? '01' : truncated;
  }

  static String _extensionForMimeType(String mimeType) {
    final lower = mimeType.trim().toLowerCase();
    switch (lower) {
      case 'application/pdf':
        return 'pdf';
      case 'image/png':
        return 'png';
      case 'image/jpeg':
      case 'image/jpg':
        return 'jpg';
      case 'image/webp':
        return 'webp';
      case 'application/msword':
        return 'doc';
      case 'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
        return 'docx';
      case 'application/vnd.ms-excel':
        return 'xls';
      case 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet':
        return 'xlsx';
      case 'text/plain':
        return 'txt';
      default:
        if (lower.startsWith('image/')) {
          final raw = lower
              .substring('image/'.length)
              .split(';')
              .first
              .replaceAll(RegExp(r'[^a-z0-9]'), '');
          final limited = raw.length > 6 ? raw.substring(0, 6) : raw;
          return limited.isEmpty ? 'img' : limited;
        }
        return 'bin';
    }
  }
}
