import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/firestore_error_handler.dart';
import '../model/academic_catalog_models.dart';

abstract final class CatalogDtos {
  static College collegeFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return College(
      id: doc.id,
      nameAr: (data['nameAr'] as String?) ?? '',
      nameEn: (data['nameEn'] as String?) ?? '',
      active: (data['active'] as bool?) ?? true,
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, dynamic> collegeToCreateMap(College college) => {
        'nameAr': college.nameAr,
        'nameEn': college.nameEn,
        'active': college.active,
        'sortOrder': college.sortOrder,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Department departmentFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return Department(
      id: doc.id,
      collegeId: (data['collegeId'] as String?) ?? '',
      nameAr: (data['nameAr'] as String?) ?? '',
      nameEn: (data['nameEn'] as String?) ?? '',
      code: (data['code'] as String?) ?? '',
      active: (data['active'] as bool?) ?? true,
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
      requireScheduleChangeReason:
          (data['requireScheduleChangeReason'] as bool?) ?? false,
    );
  }

  static Map<String, dynamic> departmentToCreateMap(Department dept) => {
        'collegeId': dept.collegeId,
        'nameAr': dept.nameAr,
        'nameEn': dept.nameEn,
        'code': dept.code,
        'active': dept.active,
        'sortOrder': dept.sortOrder,
        'requireScheduleChangeReason': dept.requireScheduleChangeReason,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Major majorFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return Major(
      id: doc.id,
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      nameAr: (data['nameAr'] as String?) ?? '',
      nameEn: (data['nameEn'] as String?) ?? '',
      active: (data['active'] as bool?) ?? true,
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, dynamic> majorToCreateMap(Major major) => {
        'collegeId': major.collegeId,
        'departmentId': major.departmentId,
        'nameAr': major.nameAr,
        'nameEn': major.nameEn,
        'active': major.active,
        'sortOrder': major.sortOrder,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static StudyGroup studyGroupFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return StudyGroup(
      id: doc.id,
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      majorId: (data['majorId'] as String?) ?? '',
      nameAr: (data['nameAr'] as String?) ?? '',
      code: (data['code'] as String?) ?? '',
      active: (data['active'] as bool?) ?? true,
      sortOrder: (data['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  static Map<String, dynamic> studyGroupToCreateMap(StudyGroup group) => {
        'collegeId': group.collegeId,
        'departmentId': group.departmentId,
        'majorId': group.majorId,
        'nameAr': group.nameAr,
        'code': group.code,
        'active': group.active,
        'sortOrder': group.sortOrder,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

abstract final class DefaultAcademicCatalog {
  static const List<College> colleges = [
    College(
      id: 'col_eng',
      nameAr: 'كلية الهندسة وتقنية المعلومات',
      nameEn: 'Engineering & IT',
      sortOrder: 1,
    ),
    College(
      id: 'col_sci',
      nameAr: 'كلية العلوم الإدارية والإنسانية',
      nameEn: 'Administrative & Humanities',
      sortOrder: 2,
    ),
  ];

  static const List<Department> departments = [
    Department(
      id: 'dept_cs',
      collegeId: 'col_eng',
      nameAr: 'قسم علوم الحاسوب',
      nameEn: 'Computer Science',
      code: 'CS',
      sortOrder: 1,
    ),
    Department(
      id: 'dept_is',
      collegeId: 'col_eng',
      nameAr: 'قسم نظم المعلومات',
      nameEn: 'Information Systems',
      code: 'IS',
      sortOrder: 2,
    ),
    Department(
      id: 'dept_ce',
      collegeId: 'col_eng',
      nameAr: 'قسم هندسة الشبكات',
      nameEn: 'Network Engineering',
      code: 'NE',
      sortOrder: 3,
    ),
    Department(
      id: 'dept_ba',
      collegeId: 'col_sci',
      nameAr: 'قسم إدارة الأعمال',
      nameEn: 'Business Administration',
      code: 'BA',
      sortOrder: 4,
    ),
  ];

  static const List<Major> majors = [
    Major(
      id: 'major_ai',
      collegeId: 'col_eng',
      departmentId: 'dept_cs',
      nameAr: 'الذكاء الاصطناعي وعلوم البيانات',
      nameEn: 'AI & Data Science',
      sortOrder: 1,
    ),
    Major(
      id: 'major_se',
      collegeId: 'col_eng',
      departmentId: 'dept_cs',
      nameAr: 'هندسة البرمجيات',
      nameEn: 'Software Engineering',
      sortOrder: 2,
    ),
    Major(
      id: 'major_bis',
      collegeId: 'col_eng',
      departmentId: 'dept_is',
      nameAr: 'نظم المعلومات الإدارية',
      nameEn: 'Business Information Systems',
      sortOrder: 3,
    ),
    Major(
      id: 'major_sec',
      collegeId: 'col_eng',
      departmentId: 'dept_ce',
      nameAr: 'الأمن السيبراني والشبكات',
      nameEn: 'Cybersecurity & Networks',
      sortOrder: 4,
    ),
    Major(
      id: 'major_mgt',
      collegeId: 'col_sci',
      departmentId: 'dept_ba',
      nameAr: 'الإدارة الرقمية',
      nameEn: 'Digital Management',
      sortOrder: 5,
    ),
  ];

  static const List<StudyGroup> studyGroups = [
    StudyGroup(
      id: 'grp_cs_a',
      collegeId: 'col_eng',
      departmentId: 'dept_cs',
      nameAr: 'المجموعة A',
      code: 'A',
      sortOrder: 1,
    ),
    StudyGroup(
      id: 'grp_cs_b',
      collegeId: 'col_eng',
      departmentId: 'dept_cs',
      nameAr: 'المجموعة B',
      code: 'B',
      sortOrder: 2,
    ),
    StudyGroup(
      id: 'grp_is_a',
      collegeId: 'col_eng',
      departmentId: 'dept_is',
      nameAr: 'المجموعة A',
      code: 'A',
      sortOrder: 3,
    ),
    StudyGroup(
      id: 'grp_ce_a',
      collegeId: 'col_eng',
      departmentId: 'dept_ce',
      nameAr: 'المجموعة A',
      code: 'A',
      sortOrder: 4,
    ),
    StudyGroup(
      id: 'grp_ba_a',
      collegeId: 'col_sci',
      departmentId: 'dept_ba',
      nameAr: 'المجموعة A',
      code: 'A',
      sortOrder: 5,
    ),
  ];
}

abstract interface class CatalogModel {
  Stream<List<College>> observeColleges({bool includeInactive = false});
  Stream<List<Department>> observeDepartments({bool includeInactive = false});
  Stream<List<Major>> observeMajors({bool includeInactive = false});
  Stream<List<StudyGroup>> observeStudyGroups({bool includeInactive = false});
  Future<void> seedInitialCatalogIfEmpty();
  Future<void> saveCollege(College college);
  Future<void> saveDepartment(Department department);
  Future<void> updateDepartmentScheduleChangePolicy(
    String departmentId,
    bool requireReason,
  );
  Future<void> saveMajor(Major major);
  Future<void> saveStudyGroup(StudyGroup studyGroup);
}

class FirestoreCatalogModel implements CatalogModel {
  FirestoreCatalogModel({required this.db, FirebaseAuth? auth})
      : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final FirebaseAuth auth;

  Query<Map<String, dynamic>> _scopedQuery(
    String collection,
    bool includeInactive,
  ) {
    final col = db.collection(collection);
    return includeInactive ? col : col.where('active', isEqualTo: true);
  }

  @override
  Stream<List<College>> observeColleges({bool includeInactive = false}) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return _scopedQuery('colleges', includeInactive)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(CatalogDtos.collegeFromDoc).toList()
            ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
          return items.isEmpty ? DefaultAcademicCatalog.colleges : items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'colleges',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Stream<List<Department>> observeDepartments({bool includeInactive = false}) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return _scopedQuery('departments', includeInactive)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(CatalogDtos.departmentFromDoc).toList()
            ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
          return items.isEmpty ? DefaultAcademicCatalog.departments : items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'departments',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Stream<List<Major>> observeMajors({bool includeInactive = false}) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return _scopedQuery('majors', includeInactive)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(CatalogDtos.majorFromDoc).toList()
            ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
          return items.isEmpty ? DefaultAcademicCatalog.majors : items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'majors',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Stream<List<StudyGroup>> observeStudyGroups({bool includeInactive = false}) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return _scopedQuery('study_groups', includeInactive)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(CatalogDtos.studyGroupFromDoc).toList()
            ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
          return items.isEmpty ? DefaultAcademicCatalog.studyGroups : items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'study_groups',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Future<void> seedInitialCatalogIfEmpty() async {
    var targetPath = 'colleges';
    try {
      final existingColleges = await db.collection('colleges').limit(1).get();
      if (existingColleges.docs.isEmpty) {
        final batch = db.batch();
        for (final college in DefaultAcademicCatalog.colleges) {
          batch.set(
            db.collection('colleges').doc(college.id),
            CatalogDtos.collegeToCreateMap(college),
          );
        }
        for (final dept in DefaultAcademicCatalog.departments) {
          batch.set(
            db.collection('departments').doc(dept.id),
            CatalogDtos.departmentToCreateMap(dept),
          );
        }
        for (final major in DefaultAcademicCatalog.majors) {
          batch.set(
            db.collection('majors').doc(major.id),
            CatalogDtos.majorToCreateMap(major),
          );
        }
        for (final group in DefaultAcademicCatalog.studyGroups) {
          batch.set(
            db.collection('study_groups').doc(group.id),
            CatalogDtos.studyGroupToCreateMap(group),
          );
        }
        await batch.commit();
      } else {
        targetPath = 'study_groups';
        final existingGroups =
            await db.collection('study_groups').limit(1).get();
        if (existingGroups.docs.isEmpty) {
          final batch = db.batch();
          for (final group in DefaultAcademicCatalog.studyGroups) {
            batch.set(
              db.collection('study_groups').doc(group.id),
              CatalogDtos.studyGroupToCreateMap(group),
            );
          }
          await batch.commit();
        }
      }
    } catch (e) {
      handleFirestoreError(e, OperationType.write, targetPath, auth: auth);
      rethrow;
    }
  }

  @override
  Future<void> saveCollege(College college) async {
    try {
      final ref = college.id.trim().isEmpty
          ? db.collection('colleges').doc()
          : db.collection('colleges').doc(college.id);
      final exists = college.id.trim().isNotEmpty && (await ref.get()).exists;
      if (exists) {
        await ref.update({
          'nameAr': college.nameAr,
          'nameEn': college.nameEn,
          'active': college.active,
          'sortOrder': college.sortOrder,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.set(CatalogDtos.collegeToCreateMap(college));
      }
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.write,
        'colleges/${college.id}',
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> saveDepartment(Department department) async {
    try {
      final ref = department.id.trim().isEmpty
          ? db.collection('departments').doc()
          : db.collection('departments').doc(department.id);
      final exists =
          department.id.trim().isNotEmpty && (await ref.get()).exists;
      if (exists) {
        await ref.update({
          'collegeId': department.collegeId,
          'nameAr': department.nameAr,
          'nameEn': department.nameEn,
          'code': department.code,
          'active': department.active,
          'sortOrder': department.sortOrder,
          'requireScheduleChangeReason': department.requireScheduleChangeReason,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.set(CatalogDtos.departmentToCreateMap(department));
      }
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.write,
        'departments/${department.id}',
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> updateDepartmentScheduleChangePolicy(
    String departmentId,
    bool requireReason,
  ) async {
    if (departmentId.trim().isEmpty) {
      throw ArgumentError('departmentId must not be empty');
    }
    try {
      await db.collection('departments').doc(departmentId).update({
        'requireScheduleChangeReason': requireReason,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.update,
        'departments/$departmentId',
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> saveMajor(Major major) async {
    try {
      final ref = major.id.trim().isEmpty
          ? db.collection('majors').doc()
          : db.collection('majors').doc(major.id);
      final exists = major.id.trim().isNotEmpty && (await ref.get()).exists;
      if (exists) {
        await ref.update({
          'collegeId': major.collegeId,
          'departmentId': major.departmentId,
          'nameAr': major.nameAr,
          'nameEn': major.nameEn,
          'active': major.active,
          'sortOrder': major.sortOrder,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.set(CatalogDtos.majorToCreateMap(major));
      }
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.write,
        'majors/${major.id}',
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> saveStudyGroup(StudyGroup studyGroup) async {
    try {
      final ref = studyGroup.id.trim().isEmpty
          ? db.collection('study_groups').doc()
          : db.collection('study_groups').doc(studyGroup.id);
      final exists =
          studyGroup.id.trim().isNotEmpty && (await ref.get()).exists;
      if (exists) {
        await ref.update({
          'collegeId': studyGroup.collegeId,
          'departmentId': studyGroup.departmentId,
          'majorId': studyGroup.majorId,
          'nameAr': studyGroup.nameAr,
          'code': studyGroup.code,
          'active': studyGroup.active,
          'sortOrder': studyGroup.sortOrder,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await ref.set(CatalogDtos.studyGroupToCreateMap(studyGroup));
      }
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.write,
        'study_groups/${studyGroup.id}',
        auth: auth,
      );
      rethrow;
    }
  }
}
