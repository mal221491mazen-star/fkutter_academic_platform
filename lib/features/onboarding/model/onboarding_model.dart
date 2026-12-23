import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/catalog/catalog_model.dart';
import '../../../core/config/bootstrap_constants.dart';
import '../../../core/identity/user_profile_model.dart';
import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/batch_commit_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/roster/roster_model.dart';
import '../../../core/spreadsheet/import_security_hasher.dart';
import '../../auth/model/auth_model.dart';

@immutable
class EnrollmentCatalogData {
  const EnrollmentCatalogData({
    required this.profile,
    required this.colleges,
    required this.departments,
    required this.majors,
    this.studyGroups = const [],
  });

  final UserProfile? profile;
  final List<College> colleges;
  final List<Department> departments;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
}

class OnboardingModel {
  OnboardingModel({
    this.authModel,
    required this.userProfileModel,
    this.catalogModel,
    this.rosterModel,
    this.onBootstrapAdminData,
  });

  final AuthModel? authModel;
  final UserProfileModel userProfileModel;
  final CatalogModel? catalogModel;
  final RosterModel? rosterModel;
  final Future<void> Function(AuthUserSession session)? onBootstrapAdminData;

  Stream<EnrollmentCatalogData> observeEnrollmentGate(String uid) {
    final catalog = catalogModel;
    if (catalog == null) {
      throw StateError('CatalogModel is required to observe enrollment gate.');
    }

    final controller = StreamController<EnrollmentCatalogData>();
    UserProfile? latestProfile;
    List<College> latestColleges = const [];
    List<Department> latestDepartments = const [];
    List<Major> latestMajors = const [];
    List<StudyGroup> latestGroups = const [];

    var hasProfile = false;
    var hasColleges = false;
    var hasDepartments = false;
    var hasMajors = false;
    var hasGroups = false;

    void emitIfReady() {
      if (controller.isClosed) return;
      if (!hasProfile ||
          !hasColleges ||
          !hasDepartments ||
          !hasMajors ||
          !hasGroups) {
        return;
      }
      controller.add(
        EnrollmentCatalogData(
          profile: latestProfile,
          colleges: latestColleges,
          departments: latestDepartments,
          majors: latestMajors,
          studyGroups: latestGroups,
        ),
      );
    }

    void forwardError(Object error) {
      if (!controller.isClosed) controller.addError(error);
    }

    final subs = <StreamSubscription<Object?>>[
      userProfileModel.observeUserProfile(uid).listen((p) {
        latestProfile = p;
        hasProfile = true;
        emitIfReady();
      }, onError: forwardError),
      catalog.observeColleges(includeInactive: false).listen((c) {
        latestColleges = c;
        hasColleges = true;
        emitIfReady();
      }, onError: forwardError),
      catalog.observeDepartments(includeInactive: false).listen((d) {
        latestDepartments = d;
        hasDepartments = true;
        emitIfReady();
      }, onError: forwardError),
      catalog.observeMajors(includeInactive: false).listen((m) {
        latestMajors = m;
        hasMajors = true;
        emitIfReady();
      }, onError: forwardError),
      catalog.observeStudyGroups(includeInactive: false).listen((g) {
        latestGroups = g;
        hasGroups = true;
        emitIfReady();
      }, onError: forwardError),
    ];

    controller.onCancel = () async {
      for (final s in subs) {
        await s.cancel();
      }
    };

    return controller.stream;
  }

  Future<void> submitEnrollment({
    required AuthUserSession session,
    required String displayName,
    required String studentNumber,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
  }) async {
    final trimmedName = displayName.trim();
    final trimmedStudentNo = studentNumber.trim();
    if (trimmedName.length < 2 || trimmedName.length > 100) {
      throw ArgumentError('يرجى إدخال الاسم الكامل (حرفان على الأقل).');
    }
    if (collegeId.trim().isEmpty ||
        departmentId.trim().isEmpty ||
        majorId.trim().isEmpty) {
      throw ArgumentError(
        'يرجى اختيار الكلية والقسم والتخصص من القوائم المعتمدة.',
      );
    }
    if (academicYear == AcademicYear.all) {
      throw ArgumentError('يرجى تحديد السنة الدراسية.');
    }
    if (trimmedStudentNo.length < 3 || trimmedStudentNo.length > 30) {
      throw ArgumentError('يرجى إدخال الرقم الجامعي بشكل صحيح.');
    }
    await userProfileModel.upsertOwnEnrollment(
      session: session,
      displayName: trimmedName,
      studentNumber: trimmedStudentNo,
      collegeId: collegeId,
      departmentId: departmentId,
      majorId: majorId,
      groupId: groupId.trim(),
      academicYear: academicYear,
    );
  }

  Future<RosterClaimOutcome> claimStudentRoster({
    required AuthUserSession session,
    required String displayName,
    required String studentNumber,
    String? activationCode,
  }) async {
    final roster = rosterModel;
    if (roster == null) {
      throw StateError('RosterModel is required to claim roster.');
    }
    final cleanNo = ImportSecurityHasher.normalizeDigits(studentNumber).trim();
    if (cleanNo.length < 3 || cleanNo.length > 30) {
      throw ArgumentError('يرجى إدخال رقم جامعي صحيح (3 أحرف على الأقل).');
    }
    return roster.attemptRosterSelfBind(
      session: session,
      displayName: displayName.trim(),
      studentNumber: cleanNo,
      activationCode: activationCode?.trim(),
    );
  }

  Future<void> bootstrapAcademicDataIfEligible(AuthUserSession session) async {
    if (session.email.toLowerCase() ==
        BootstrapConstants.bootstrappedAdminEmail.toLowerCase()) {
      await userProfileModel.ensureBootstrappedAdminProfile(session);
      await catalogModel?.seedInitialCatalogIfEmpty();
      if (onBootstrapAdminData != null) {
        await onBootstrapAdminData!(session);
      }
    }
  }

  Future<void> signOut() async {
    await authModel?.signOut();
  }
}
