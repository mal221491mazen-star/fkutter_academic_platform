/// Domain enums ported verbatim from Kotlin `core/model/AcademicEnums.kt`.
enum WeekdayArabic {
  saturday('السبت', 1),
  sunday('الأحد', 2),
  monday('الاثنين', 3),
  tuesday('الثلاثاء', 4),
  wednesday('الأربعاء', 5),
  thursday('الخميس', 6);

  const WeekdayArabic(this.arabicLabel, this.sortOrder);

  final String arabicLabel;
  final int sortOrder;

  String get wireName => name.toUpperCase();

  static WeekdayArabic fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return WeekdayArabic.saturday;
  }

  static WeekdayArabic todayOrSaturday([DateTime? now]) {
    final weekday = (now ?? DateTime.now()).weekday;
    return switch (weekday) {
      DateTime.saturday => WeekdayArabic.saturday,
      DateTime.sunday => WeekdayArabic.sunday,
      DateTime.monday => WeekdayArabic.monday,
      DateTime.tuesday => WeekdayArabic.tuesday,
      DateTime.wednesday => WeekdayArabic.wednesday,
      DateTime.thursday => WeekdayArabic.thursday,
      _ => WeekdayArabic.saturday,
    };
  }
}

enum UserRole {
  student('STUDENT', 'طالب'),
  facultyMember('FACULTY_MEMBER', 'عضو هيئة تدريس'),
  departmentHead('DEPARTMENT_HEAD', 'رئيس قسم'),
  dean('DEAN', 'عميد'),
  systemAdmin('SYSTEM_ADMIN', 'مشرف نظام');

  const UserRole(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static UserRole fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return UserRole.student;
  }
}

enum StudentVerificationMethod {
  none('NONE', 'مراجعة إدارية'),
  emailMatch('EMAIL_MATCH', 'تطابق البريد الجامعي'),
  activationCode('ACTIVATION_CODE', 'رمز تفعيل لمرة واحدة'),
  adminManual('ADMIN_MANUAL', 'اعتماد إداري مباشر');

  const StudentVerificationMethod(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static StudentVerificationMethod fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return StudentVerificationMethod.none;
  }
}

enum AffiliationRequestStatus {
  pending('PENDING', 'قيد المراجعة'),
  approved('APPROVED', 'معتمد'),
  rejected('REJECTED', 'مرفوض');

  const AffiliationRequestStatus(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static AffiliationRequestStatus fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return AffiliationRequestStatus.pending;
  }
}

enum VerificationStatus {
  pending('PENDING', 'قيد المراجعة'),
  approved('APPROVED', 'معتمد'),
  rejected('REJECTED', 'مرفوض'),
  suspended('SUSPENDED', 'موقوف');

  const VerificationStatus(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static VerificationStatus fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return VerificationStatus.pending;
  }
}

enum PostCategory {
  announcement('ANNOUNCEMENT', 'إعلان'),
  schedule('SCHEDULE', 'جدول'),
  regulation('REGULATION', 'لائحة'),
  document('DOCUMENT', 'مستند'),
  task('TASK', 'مهمة');

  const PostCategory(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static PostCategory fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return PostCategory.announcement;
  }
}

enum AcademicPostScope {
  department('DEPARTMENT', 'نطاق القسم'),
  university('UNIVERSITY', 'نطاق الجامعة');

  const AcademicPostScope(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static AcademicPostScope fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return AcademicPostScope.department;
  }
}

enum RegulationScope {
  university('UNIVERSITY', 'لائحة جامعة'),
  department('DEPARTMENT', 'لائحة قسم');

  const RegulationScope(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static RegulationScope fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return RegulationScope.university;
  }
}

enum AnnouncementType {
  generalNews('GENERAL_NEWS', 'خبر القسم'),
  academicUpdate('ACADEMIC_UPDATE', 'تحديث أكاديمي'),
  urgent('URGENT', 'عاجل ومهم'),
  examNotice('EXAM_NOTICE', 'تعميم اختبارات'),
  event('EVENT', 'فعالية ولقاء');

  const AnnouncementType(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static AnnouncementType fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return AnnouncementType.generalNews;
  }
}

enum PostStatus {
  draft('DRAFT', 'مسودة'),
  published('PUBLISHED', 'منشور'),
  archived('ARCHIVED', 'مؤرشف'),
  withdrawn('WITHDRAWN', 'مسحوب');

  const PostStatus(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static PostStatus fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return PostStatus.draft;
  }
}

enum AcademicYear {
  all('ALL', 'جميع السنوات'),
  year1('YEAR_1', 'السنة الأولى'),
  year2('YEAR_2', 'السنة الثانية'),
  year3('YEAR_3', 'السنة الثالثة'),
  year4('YEAR_4', 'السنة الرابعة'),
  year5('YEAR_5', 'السنة الخامسة');

  const AcademicYear(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static const List<AcademicYear> selectableStudentYears = [
    AcademicYear.year1,
    AcademicYear.year2,
    AcademicYear.year3,
    AcademicYear.year4,
    AcademicYear.year5,
  ];

  static AcademicYear fromRaw(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return AcademicYear.all;
  }
}
