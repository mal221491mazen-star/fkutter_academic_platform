import 'package:flutter/foundation.dart';

/// Academic catalog hierarchy models with stable IDs.
/// Ported from Kotlin `core/model/AcademicCatalogModels.kt`.
@immutable
class College {
  const College({
    required this.id,
    required this.nameAr,
    this.nameEn = '',
    this.active = true,
    this.sortOrder = 0,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final bool active;
  final int sortOrder;

  College copyWith({
    String? id,
    String? nameAr,
    String? nameEn,
    bool? active,
    int? sortOrder,
  }) =>
      College(
        id: id ?? this.id,
        nameAr: nameAr ?? this.nameAr,
        nameEn: nameEn ?? this.nameEn,
        active: active ?? this.active,
        sortOrder: sortOrder ?? this.sortOrder,
      );
}

@immutable
class Department {
  const Department({
    required this.id,
    required this.collegeId,
    required this.nameAr,
    this.nameEn = '',
    this.code = '',
    this.active = true,
    this.sortOrder = 0,
    this.requireScheduleChangeReason = false,
  });

  final String id;
  final String collegeId;
  final String nameAr;
  final String nameEn;
  final String code;
  final bool active;
  final int sortOrder;
  final bool requireScheduleChangeReason;

  Department copyWith({
    String? id,
    String? collegeId,
    String? nameAr,
    String? nameEn,
    String? code,
    bool? active,
    int? sortOrder,
    bool? requireScheduleChangeReason,
  }) =>
      Department(
        id: id ?? this.id,
        collegeId: collegeId ?? this.collegeId,
        nameAr: nameAr ?? this.nameAr,
        nameEn: nameEn ?? this.nameEn,
        code: code ?? this.code,
        active: active ?? this.active,
        sortOrder: sortOrder ?? this.sortOrder,
        requireScheduleChangeReason:
            requireScheduleChangeReason ?? this.requireScheduleChangeReason,
      );
}

@immutable
class Major {
  const Major({
    required this.id,
    required this.collegeId,
    required this.departmentId,
    required this.nameAr,
    this.nameEn = '',
    this.active = true,
    this.sortOrder = 0,
  });

  final String id;
  final String collegeId;
  final String departmentId;
  final String nameAr;
  final String nameEn;
  final bool active;
  final int sortOrder;

  Major copyWith({
    String? id,
    String? collegeId,
    String? departmentId,
    String? nameAr,
    String? nameEn,
    bool? active,
    int? sortOrder,
  }) =>
      Major(
        id: id ?? this.id,
        collegeId: collegeId ?? this.collegeId,
        departmentId: departmentId ?? this.departmentId,
        nameAr: nameAr ?? this.nameAr,
        nameEn: nameEn ?? this.nameEn,
        active: active ?? this.active,
        sortOrder: sortOrder ?? this.sortOrder,
      );
}

@immutable
class StudyGroup {
  const StudyGroup({
    required this.id,
    required this.collegeId,
    required this.departmentId,
    this.majorId = '',
    required this.nameAr,
    this.code = '',
    this.active = true,
    this.sortOrder = 0,
  });

  final String id;
  final String collegeId;
  final String departmentId;
  final String majorId;
  final String nameAr;
  final String code;
  final bool active;
  final int sortOrder;

  StudyGroup copyWith({
    String? id,
    String? collegeId,
    String? departmentId,
    String? majorId,
    String? nameAr,
    String? code,
    bool? active,
    int? sortOrder,
  }) =>
      StudyGroup(
        id: id ?? this.id,
        collegeId: collegeId ?? this.collegeId,
        departmentId: departmentId ?? this.departmentId,
        majorId: majorId ?? this.majorId,
        nameAr: nameAr ?? this.nameAr,
        code: code ?? this.code,
        active: active ?? this.active,
        sortOrder: sortOrder ?? this.sortOrder,
      );
}
