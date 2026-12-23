import 'package:flutter/foundation.dart';

import '../../../core/model/academic_enums.dart';

@immutable
class RegulationDocument {
  const RegulationDocument({
    required this.id,
    required this.title,
    required this.description,
    required this.documentCode,
    required this.scope,
    required this.collegeId,
    required this.departmentId,
    required this.academicLevel,
    required this.versionLabel,
    required this.fileName,
    required this.fileSizeBytes,
    required this.pdfUrl,
    required this.articleHighlights,
    this.active = true,
    required this.createdByUid,
    this.createdAtMillis = 0,
    this.updatedAtMillis = 0,
  });

  final String id;
  final String title;
  final String description;
  final String documentCode;
  final RegulationScope scope;
  final String collegeId;
  final String departmentId;
  final AcademicYear academicLevel;
  final String versionLabel;
  final String fileName;
  final int fileSizeBytes;
  final String pdfUrl;
  final String articleHighlights;
  final bool active;
  final String createdByUid;
  final int createdAtMillis;
  final int updatedAtMillis;

  String get formattedSize {
    if (fileSizeBytes <= 0) return 'PDF رسمي';
    if (fileSizeBytes < 1024) return '$fileSizeBytes بايت';
    if (fileSizeBytes < 1024 * 1024) return '${fileSizeBytes ~/ 1024} ك.ب';
    return '${(fileSizeBytes / (1024.0 * 1024.0)).toStringAsFixed(1)} م.ب';
  }
}
