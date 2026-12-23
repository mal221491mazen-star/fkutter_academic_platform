import '../model/academic_catalog_models.dart';
import '../model/academic_enums.dart';
import 'import_security_hasher.dart';

/// Arabic-aware lookup and header normalization helper.
/// Ported from Kotlin `core/spreadsheet/AcademicLookupHelper.kt`.
abstract final class AcademicLookupHelper {
  static final RegExp _arabicRange = RegExp(r'[\u0600-\u06FF]');

  static String normalizeHeaderToken(String raw) {
    final normalizedBase = ImportSecurityHasher.normalizeDigits(raw)
        .trim()
        .toLowerCase()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا');
    final spaced = normalizedBase.replaceAll(RegExp(r'\s+'), ' ');
    if (_arabicRange.hasMatch(spaced)) {
      return spaced;
    }
    return normalizedBase
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'[_\s]+'), ' ')
        .trim()
        .replaceAll(' ', '_');
  }

  static String normalizeLookup(String raw) {
    return ImportSecurityHasher.normalizeDigits(raw)
        .trim()
        .toLowerCase()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static Department? resolveDepartment(
    String raw,
    List<Department> departments,
  ) {
    final norm = normalizeLookup(raw);
    if (norm.isEmpty) return null;
    for (final d in departments) {
      if (normalizeLookup(d.id) == norm ||
          normalizeLookup(d.code) == norm ||
          normalizeLookup(d.nameAr) == norm ||
          (d.nameEn.trim().isNotEmpty && normalizeLookup(d.nameEn) == norm)) {
        return d;
      }
    }
    return null;
  }

  static Major? resolveMajor(
    String raw,
    String departmentId,
    List<Major> majors,
  ) {
    final norm = normalizeLookup(raw);
    if (norm.isEmpty) return null;
    for (final m in majors) {
      if (m.departmentId != departmentId) continue;
      if (normalizeLookup(m.id) == norm ||
          normalizeLookup(m.nameAr) == norm ||
          (m.nameEn.trim().isNotEmpty && normalizeLookup(m.nameEn) == norm)) {
        return m;
      }
    }
    return null;
  }

  static String _stripGroupPrefixes(String value) {
    var s = value;
    for (final prefix in const [
      'مجموعه ',
      'مجموعة ',
      'شعبه ',
      'شعبة ',
      'group ',
    ]) {
      if (s.startsWith(prefix)) {
        s = s.substring(prefix.length);
      }
    }
    return s.trim();
  }

  static StudyGroup? resolveStudyGroup(
    String raw,
    String departmentId,
    String majorId,
    List<StudyGroup> groups,
  ) {
    final norm = _stripGroupPrefixes(normalizeLookup(raw));
    if (norm.isEmpty) return null;
    for (final g in groups) {
      final matchesScope = g.departmentId == departmentId &&
          (g.majorId.trim().isEmpty ||
              majorId.trim().isEmpty ||
              g.majorId == majorId);
      if (!matchesScope) continue;
      final normalizedName = normalizeLookup(g.nameAr);
      if (normalizeLookup(g.id) == norm ||
          normalizeLookup(g.code) == norm ||
          normalizedName == norm ||
          _stripGroupPrefixes(normalizedName) == norm) {
        return g;
      }
    }
    return null;
  }

  static AcademicYear? parseAcademicYear(String raw) {
    final norm = ImportSecurityHasher.normalizeDigits(raw)
        .trim()
        .toLowerCase()
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('ة', 'ه');
    if (const {
      '1',
      'year_1',
      'year 1',
      'الاولى',
      'اولى',
      'السنه الاولى',
      'المستوى الاول',
      'سنه 1',
      '1st',
    }.contains(norm)) {
      return AcademicYear.year1;
    }
    if (const {
      '2',
      'year_2',
      'year 2',
      'الثانيه',
      'ثانيه',
      'السنه الثانيه',
      'المستوى الثاني',
      'سنه 2',
      '2nd',
    }.contains(norm)) {
      return AcademicYear.year2;
    }
    if (const {
      '3',
      'year_3',
      'year 3',
      'الثالثه',
      'ثالثه',
      'السنه الثالثه',
      'المستوى الثالث',
      'سنه 3',
      '3rd',
    }.contains(norm)) {
      return AcademicYear.year3;
    }
    if (const {
      '4',
      'year_4',
      'year 4',
      'الرابعه',
      'رابعه',
      'السنه الرابعه',
      'المستوى الرابع',
      'سنه 4',
      '4th',
    }.contains(norm)) {
      return AcademicYear.year4;
    }
    if (const {
      '5',
      'year_5',
      'year 5',
      'الخامسه',
      'خامسه',
      'السنه الخامسه',
      'المستوى الخامس',
      'سنه 5',
      '5th',
    }.contains(norm)) {
      return AcademicYear.year5;
    }
    if (const {'all', 'الكل', 'جميع السنوات', 'مشترك'}.contains(norm)) {
      return AcademicYear.all;
    }
    return null;
  }
}
