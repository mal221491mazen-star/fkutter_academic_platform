import 'package:flutter/foundation.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/spreadsheet/academic_lookup_helper.dart';
import '../../../core/spreadsheet/import_security_hasher.dart';
import '../../../core/spreadsheet/spreadsheet_parser.dart';

enum StudentImportRowStatus {
  newEntry('سجل جديد'),
  unchanged('مطابق بدون تغيير'),
  updateProposed('تحديث مقترح'),
  conflictBound('تعارض مع حساب مرتبط'),
  duplicateInFile('مكرر داخل الملف'),
  error('خطأ في البيانات');

  const StudentImportRowStatus(this.arabicLabel);

  final String arabicLabel;
}

@immutable
class AnalyzedStudentImportRow {
  const AnalyzedStudentImportRow({
    required this.rowNumber,
    required this.rawStudentNumber,
    required this.rawFullName,
    required this.rawDepartment,
    required this.rawMajor,
    required this.rawGroup,
    required this.rawAcademicYear,
    required this.rawEmail,
    this.resolvedEntry,
    this.existingEntry,
    this.plainActivationCode = '',
    required this.status,
    this.errors = const [],
    this.diffSummary = '',
  });

  final int rowNumber;
  final String rawStudentNumber;
  final String rawFullName;
  final String rawDepartment;
  final String rawMajor;
  final String rawGroup;
  final String rawAcademicYear;
  final String rawEmail;
  final StudentRosterEntry? resolvedEntry;
  final StudentRosterEntry? existingEntry;
  final String plainActivationCode;
  final StudentImportRowStatus status;
  final List<String> errors;
  final String diffSummary;

  bool get isApplicable =>
      status == StudentImportRowStatus.newEntry ||
      status == StudentImportRowStatus.updateProposed;
}

@immutable
class StudentRosterImportAnalysis {
  const StudentRosterImportAnalysis({
    required this.fileName,
    required this.formatLabel,
    required this.sheetName,
    required this.targetDepartmentId,
    required this.rows,
    this.missingRequiredColumns = const [],
  });

  final String fileName;
  final String formatLabel;
  final String sheetName;
  final String targetDepartmentId;
  final List<AnalyzedStudentImportRow> rows;
  final List<String> missingRequiredColumns;

  int get totalRows => rows.length;
  int get newCount =>
      rows.where((r) => r.status == StudentImportRowStatus.newEntry).length;
  int get updateProposedCount => rows
      .where((r) => r.status == StudentImportRowStatus.updateProposed)
      .length;
  int get unchangedCount =>
      rows.where((r) => r.status == StudentImportRowStatus.unchanged).length;
  int get conflictBoundCount => rows
      .where((r) => r.status == StudentImportRowStatus.conflictBound)
      .length;
  int get duplicateInFileCount => rows
      .where((r) => r.status == StudentImportRowStatus.duplicateInFile)
      .length;
  int get errorCount =>
      rows.where((r) => r.status == StudentImportRowStatus.error).length;
  int get validApplicableCount => rows.where((r) => r.isApplicable).length;
}

/// Validates spreadsheet student roster rows, enforces department scope, prevents
/// mutating already-bound student records, and prepares SHA-256 activation tickets.
/// Ported verbatim from Kotlin `features/governance/model/StudentRosterImportAnalyzer.kt`.
abstract final class StudentRosterImportAnalyzer {
  static final RegExp _emailRegex =
      RegExp(r'^[A-Za-z0-9+_.-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');
  static final RegExp _studentNoIdRegex = RegExp(r'^[A-Za-z0-9_\-]+$');

  static StudentRosterImportAnalysis analyze({
    required ParsedSpreadsheet spreadsheet,
    required UserProfile actor,
    required String authorizedDepartmentId,
    required List<Department> departments,
    required List<Major> majors,
    required List<StudyGroup> groups,
    required List<StudentRosterEntry> existingRoster,
  }) {
    final headerMap = _mapHeaders(spreadsheet.headers);
    final missingCols = <String>[
      if (headerMap['studentNumber'] == null) 'الرقم الجامعي',
      if (headerMap['fullName'] == null) 'اسم الطالب',
      if (headerMap['department'] == null) 'القسم',
      if (headerMap['major'] == null) 'التخصص',
      if (headerMap['group'] == null) 'المجموعة',
      if (headerMap['academicYear'] == null) 'السنة الدراسية',
    ];

    if (missingCols.isNotEmpty) {
      return StudentRosterImportAnalysis(
        fileName: spreadsheet.fileName,
        formatLabel: spreadsheet.formatLabel,
        sheetName: spreadsheet.sheetName,
        targetDepartmentId: authorizedDepartmentId,
        rows: const [],
        missingRequiredColumns: missingCols,
      );
    }

    final existingByNumber = <String, StudentRosterEntry>{
      for (final e in existingRoster)
        ImportSecurityHasher.normalizeStudentNumber(e.studentNumber): e,
    };
    final seenInFile = <String, int>{};
    final analyzed = <AnalyzedStudentImportRow>[];

    for (final row in spreadsheet.rows) {
      String cell(String key) {
        final idx = headerMap[key];
        if (idx == null || idx >= row.cells.length) return '';
        return row.cells[idx].trim();
      }

      final rawStudentNo = cell('studentNumber');
      final normStudentNo =
          ImportSecurityHasher.normalizeStudentNumber(rawStudentNo);
      final rawName = cell('fullName');
      final rawDept = cell('department');
      final rawMajor = cell('major');
      final rawGroup = cell('group');
      final rawYear = cell('academicYear');
      final rawEmail = cell('universityEmail').toLowerCase();
      final rawCode = cell('activationCode').trim();

      final errors = <String>[];

      if (normStudentNo.length < 3 ||
          normStudentNo.length > 30 ||
          !_studentNoIdRegex.hasMatch(normStudentNo)) {
        errors.add(
          'الرقم الجامعي فارغ أو يحتوي رموزًا غير صالحة (المسموح: حروف إنجليزية وأرقام و - و _)',
        );
      }
      if (rawName.length < 2 || rawName.length > 100) {
        errors.add('اسم الطالب مطلوب (حرفان على الأقل)');
      }

      final matchedDept =
          AcademicLookupHelper.resolveDepartment(rawDept, departments);
      if (matchedDept == null) {
        errors.add('القسم «${rawDept.isEmpty ? "-" : rawDept}» غير معرف في النظام');
      } else {
        final isAuthorized = actor.canManageDepartment(matchedDept.id) &&
            (authorizedDepartmentId.trim().isEmpty ||
                actor.isSystemAdmin ||
                matchedDept.id == authorizedDepartmentId);
        if (!isAuthorized) {
          errors.add(
            'لا يُسمح باستيراد طلاب لقسم غير مصرح لك بإدارته (${matchedDept.nameAr})',
          );
        }
      }

      final matchedMajor = matchedDept != null
          ? AcademicLookupHelper.resolveMajor(rawMajor, matchedDept.id, majors)
          : null;
      if (matchedDept != null && matchedMajor == null) {
        errors.add(
          'التخصص «${rawMajor.isEmpty ? "-" : rawMajor}» لا يتبع قسم ${matchedDept.nameAr}',
        );
      }

      final matchedGroup = matchedDept != null
          ? AcademicLookupHelper.resolveStudyGroup(
              rawGroup,
              matchedDept.id,
              matchedMajor?.id ?? '',
              groups,
            )
          : null;
      if (matchedDept != null && matchedGroup == null) {
        errors.add(
          'المجموعة «${rawGroup.isEmpty ? "-" : rawGroup}» غير موجودة ضمن مجموعات القسم',
        );
      }

      final parsedYear = AcademicLookupHelper.parseAcademicYear(rawYear);
      if (parsedYear == null || parsedYear == AcademicYear.all) {
        errors.add(
          'السنة الدراسية «${rawYear.isEmpty ? "-" : rawYear}» غير صالحة (يجب تحديد سنة من 1 إلى 5)',
        );
      }

      if (rawEmail.isNotEmpty && !_emailRegex.hasMatch(rawEmail)) {
        errors.add('صيغة البريد الجامعي غير صالحة ($rawEmail)');
      }

      final firstSeenRow =
          normStudentNo.isNotEmpty ? seenInFile[normStudentNo] : null;
      if (firstSeenRow != null) {
        analyzed.add(
          AnalyzedStudentImportRow(
            rowNumber: row.rowNumber,
            rawStudentNumber: normStudentNo,
            rawFullName: rawName,
            rawDepartment: rawDept,
            rawMajor: rawMajor,
            rawGroup: rawGroup,
            rawAcademicYear: rawYear,
            rawEmail: rawEmail,
            status: StudentImportRowStatus.duplicateInFile,
            errors: [
              'رقم جامعي مكرر داخل الملف (سبق ظهوره في الصف $firstSeenRow)',
              ...errors,
            ],
          ),
        );
        continue;
      }
      if (normStudentNo.isNotEmpty) {
        seenInFile[normStudentNo] = row.rowNumber;
      }

      if (errors.isNotEmpty ||
          matchedDept == null ||
          matchedMajor == null ||
          matchedGroup == null ||
          parsedYear == null) {
        analyzed.add(
          AnalyzedStudentImportRow(
            rowNumber: row.rowNumber,
            rawStudentNumber:
                normStudentNo.isEmpty ? rawStudentNo : normStudentNo,
            rawFullName: rawName,
            rawDepartment: rawDept,
            rawMajor: rawMajor,
            rawGroup: rawGroup,
            rawAcademicYear: rawYear,
            rawEmail: rawEmail,
            status: StudentImportRowStatus.error,
            errors: errors,
          ),
        );
        continue;
      }

      final existing = existingByNumber[normStudentNo];
      final effectiveCode = rawCode.isNotEmpty
          ? rawCode
          : (existing != null && existing.activationCodeSha256.trim().isNotEmpty
              ? ''
              : _generateDeterministicFallbackCode(normStudentNo));
      final codeHash = effectiveCode.isNotEmpty
          ? ImportSecurityHasher.buildActivationTicketKey(
              normStudentNo,
              effectiveCode,
            )
          : (existing?.activationCodeSha256 ?? '');

      final entry = StudentRosterEntry(
        studentNumber: normStudentNo,
        fullName: rawName,
        collegeId: matchedDept.collegeId,
        departmentId: matchedDept.id,
        majorId: matchedMajor.id,
        groupId: matchedGroup.id,
        academicYear: parsedYear,
        universityEmail: rawEmail,
        activationCodeSha256: codeHash,
        boundUid: existing?.boundUid ?? '',
        verificationMethod:
            existing?.verificationMethod ?? StudentVerificationMethod.none,
        updatedAtMillis: DateTime.now().millisecondsSinceEpoch,
      );

      if (existing == null) {
        analyzed.add(
          AnalyzedStudentImportRow(
            rowNumber: row.rowNumber,
            rawStudentNumber: normStudentNo,
            rawFullName: rawName,
            rawDepartment: matchedDept.nameAr,
            rawMajor: matchedMajor.nameAr,
            rawGroup: matchedGroup.nameAr,
            rawAcademicYear: parsedYear.arabicLabel,
            rawEmail: rawEmail,
            resolvedEntry: entry,
            plainActivationCode: effectiveCode,
            status: StudentImportRowStatus.newEntry,
            diffSummary:
                'سيُضاف سجل جديد للطالب في ${matchedDept.nameAr} / ${matchedGroup.nameAr}',
          ),
        );
      } else {
        final changes = <String>[
          if (existing.fullName != entry.fullName)
            'الاسم: ${existing.fullName} -> ${entry.fullName}',
          if (existing.departmentId != entry.departmentId)
            'القسم: ${existing.departmentId} -> ${entry.departmentId}',
          if (existing.majorId != entry.majorId)
            'التخصص: ${existing.majorId} -> ${entry.majorId}',
          if (existing.groupId != entry.groupId)
            'المجموعة: ${existing.groupId} -> ${entry.groupId}',
          if (existing.academicYear != entry.academicYear)
            'السنة: ${existing.academicYear.arabicLabel} -> ${entry.academicYear.arabicLabel}',
          if (existing.universityEmail != entry.universityEmail &&
              entry.universityEmail.isNotEmpty)
            'البريد: ${existing.universityEmail.isEmpty ? "-" : existing.universityEmail} -> ${entry.universityEmail}',
          if (rawCode.isNotEmpty && existing.activationCodeSha256 != codeHash)
            'تحديث رمز التفعيل',
        ];

        if (changes.isEmpty) {
          analyzed.add(
            AnalyzedStudentImportRow(
              rowNumber: row.rowNumber,
              rawStudentNumber: normStudentNo,
              rawFullName: rawName,
              rawDepartment: matchedDept.nameAr,
              rawMajor: matchedMajor.nameAr,
              rawGroup: matchedGroup.nameAr,
              rawAcademicYear: parsedYear.arabicLabel,
              rawEmail: rawEmail,
              resolvedEntry: entry,
              status: StudentImportRowStatus.unchanged,
              diffSummary: 'السجل مطابق تمامًا للبيانات المحفوظة',
            ),
          );
        } else if (existing.boundUid.trim().isNotEmpty) {
          analyzed.add(
            AnalyzedStudentImportRow(
              rowNumber: row.rowNumber,
              rawStudentNumber: normStudentNo,
              rawFullName: rawName,
              rawDepartment: matchedDept.nameAr,
              rawMajor: matchedMajor.nameAr,
              rawGroup: matchedGroup.nameAr,
              rawAcademicYear: parsedYear.arabicLabel,
              rawEmail: rawEmail,
              resolvedEntry: existing,
              existingEntry: existing,
              status: StudentImportRowStatus.conflictBound,
              errors: [
                'الطالب مرتبط بالفعل بحساب موثق؛ يتطلب تغيير انتمائه مراجعة أو طلب تغيير: ${changes.join("، ")}',
              ],
              diffSummary: changes.join(' | '),
            ),
          );
        } else {
          analyzed.add(
            AnalyzedStudentImportRow(
              rowNumber: row.rowNumber,
              rawStudentNumber: normStudentNo,
              rawFullName: rawName,
              rawDepartment: matchedDept.nameAr,
              rawMajor: matchedMajor.nameAr,
              rawGroup: matchedGroup.nameAr,
              rawAcademicYear: parsedYear.arabicLabel,
              rawEmail: rawEmail,
              resolvedEntry: entry,
              existingEntry: existing,
              plainActivationCode: effectiveCode,
              status: StudentImportRowStatus.updateProposed,
              diffSummary: changes.join(' | '),
            ),
          );
        }
      }
    }

    return StudentRosterImportAnalysis(
      fileName: spreadsheet.fileName,
      formatLabel: spreadsheet.formatLabel,
      sheetName: spreadsheet.sheetName,
      targetDepartmentId: authorizedDepartmentId,
      rows: analyzed,
    );
  }

  static String _generateDeterministicFallbackCode(String studentNumber) {
    final hex = ImportSecurityHasher.sha256Hex('ACT:$studentNumber')
        .substring(0, 6)
        .toUpperCase();
    return 'U-$hex';
  }

  static Map<String, int> _mapHeaders(List<String> headers) {
    final result = <String, int>{};
    for (var idx = 0; idx < headers.length; idx++) {
      final key = AcademicLookupHelper.normalizeHeaderToken(headers[idx]);
      if (const {
        'الرقم الجامعي',
        'رقم الطالب',
        'الرقم الاكاديمي',
        'student_number',
        'studentnumber',
        'student_id',
        'studentid',
        'id',
      }.contains(key)) {
        result.putIfAbsent('studentNumber', () => idx);
      } else if (const {
        'اسم الطالب',
        'الاسم الكامل',
        'الاسم',
        'student_name',
        'studentname',
        'full_name',
        'fullname',
        'name',
      }.contains(key)) {
        result.putIfAbsent('fullName', () => idx);
      } else if (const {
        'القسم',
        'القسم العلمي',
        'department',
        'department_id',
        'department_code',
        'dept',
      }.contains(key)) {
        result.putIfAbsent('department', () => idx);
      } else if (const {
        'التخصص',
        'البرنامج',
        'البرنامج الاكاديمي',
        'major',
        'major_id',
        'specialization',
        'program',
      }.contains(key)) {
        result.putIfAbsent('major', () => idx);
      } else if (const {
        'المجموعة',
        'الشعبة',
        'المجموعه',
        'group',
        'group_id',
        'study_group',
        'section',
      }.contains(key)) {
        result.putIfAbsent('group', () => idx);
      } else if (const {
        'السنة الدراسية',
        'السنة',
        'المستوى',
        'المستوى الدراسي',
        'academic_year',
        'academicyear',
        'year',
        'level',
      }.contains(key)) {
        result.putIfAbsent('academicYear', () => idx);
      } else if (const {
        'البريد الجامعي',
        'البريد الالكتروني',
        'البريد',
        'الايميل',
        'email',
        'university_email',
        'universityemail',
      }.contains(key)) {
        result.putIfAbsent('universityEmail', () => idx);
      } else if (const {
        'رمز التفعيل',
        'كود التفعيل',
        'activation_code',
        'activationcode',
        'otp',
        'code',
      }.contains(key)) {
        result.putIfAbsent('activationCode', () => idx);
      }
    }
    return result;
  }
}
