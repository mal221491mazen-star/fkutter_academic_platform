import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Security hashing and Arabic digit normalization utilities.
/// Ported verbatim from Kotlin `core/spreadsheet/ImportSecurityHasher.kt`.
abstract final class ImportSecurityHasher {
  static String sha256Hex(String raw) {
    final digest = sha256.convert(utf8.encode(raw));
    return digest.toString();
  }

  /// MUST match `firestore.rules` and `functions/index.js`:
  /// `SHA-256("${normalizeStudentNumber(studentNumber)}:${activationCode.trim()}")`.
  static String buildActivationTicketKey(
    String studentNumber,
    String activationCode,
  ) {
    return sha256Hex(
      '${normalizeStudentNumber(studentNumber)}:${activationCode.trim()}',
    );
  }

  static String hashActivationCode(String activationCode) {
    final clean = activationCode.trim();
    return clean.isEmpty ? '' : sha256Hex(clean);
  }

  static String normalizeStudentNumber(String raw) {
    return normalizeDigits(raw).trim().toUpperCase();
  }

  /// Converts Arabic-Indic (`٠-٩`) and Extended Arabic-Indic (`۰-۹`) digits to ASCII `0-9`.
  static String normalizeDigits(String raw) {
    final sb = StringBuffer();
    for (final codeUnit in raw.codeUnits) {
      if (codeUnit >= 0x0660 && codeUnit <= 0x0669) {
        sb.writeCharCode(0x30 + (codeUnit - 0x0660));
      } else if (codeUnit >= 0x06F0 && codeUnit <= 0x06F9) {
        sb.writeCharCode(0x30 + (codeUnit - 0x06F0));
      } else {
        sb.writeCharCode(codeUnit);
      }
    }
    return sb.toString();
  }
}
