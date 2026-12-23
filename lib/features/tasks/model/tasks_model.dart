import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/audit/audit_model.dart';
import '../../../core/config/firestore_error_handler.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/notifications/notification_dispatcher.dart';
import '../../../core/storage/cloud_storage_model.dart';
import 'academic_task.dart';

abstract final class TaskDtos {
  static AcademicTask fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    bool completed = false,
    int? completedAtMillis,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];
    final rawAttachments = (data['attachments'] as List?) ?? const [];

    return AcademicTask(
      id: doc.id,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      courseCode: (data['courseCode'] as String?) ?? '',
      courseName: (data['courseName'] as String?) ?? '',
      taskType: AcademicTaskType.fromRaw(data['taskType'] as String?),
      priority: TaskPriority.fromRaw(data['priority'] as String?),
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      majorId: (data['majorId'] as String?) ?? '',
      groupId: (data['groupId'] as String?) ?? '',
      academicYear: AcademicYear.fromRaw(data['academicYear'] as String?),
      audienceKey: (data['audienceKey'] as String?) ?? '',
      dueAtMillis: (data['dueAtMillis'] as num?)?.toInt() ?? 0,
      points: (data['points'] as num?)?.toInt() ?? 0,
      instructorName: (data['instructorName'] as String?) ?? '',
      submissionMethod: (data['submissionMethod'] as String?) ?? '',
      attachments: rawAttachments
          .whereType<Map<Object?, Object?>>()
          .map(
            (m) => PostAttachment(
              fileName: (m['fileName'] as String?) ?? '',
              mimeType: (m['mimeType'] as String?) ?? '',
              sizeBytes: (m['sizeBytes'] as num?)?.toInt() ?? 0,
              urlOrReference: (m['urlOrReference'] as String?) ?? '',
            ),
          )
          .toList(),
      active: (data['active'] as bool?) ?? true,
      createdByUid: (data['createdByUid'] as String?) ?? '',
      createdByName: (data['createdByName'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
      updatedAtMillis:
          updatedAt is Timestamp ? updatedAt.millisecondsSinceEpoch : 0,
      completed: completed,
      completedAtMillis: completedAtMillis,
    );
  }

  static List<Map<String, dynamic>> _attachmentsToMaps(
    List<PostAttachment> list,
  ) =>
      list
          .map(
            (a) => {
              'fileName': a.fileName,
              'mimeType': a.mimeType,
              'sizeBytes': a.sizeBytes,
              'urlOrReference': a.urlOrReference,
            },
          )
          .toList();

  static Map<String, dynamic> toCreateMap(AcademicTask task) => {
        'title': task.title,
        'description': task.description,
        'courseCode': task.courseCode,
        'courseName': task.courseName,
        'taskType': task.taskType.wireName,
        'priority': task.priority.wireName,
        'collegeId': task.collegeId,
        'departmentId': task.departmentId,
        'majorId': task.majorId,
        'groupId': task.groupId,
        'academicYear': task.academicYear.wireName,
        'audienceKey': task.audienceKey,
        'dueAtMillis': task.dueAtMillis,
        'points': task.points,
        'instructorName': task.instructorName,
        'submissionMethod': task.submissionMethod,
        'attachments': _attachmentsToMaps(task.attachments),
        'active': task.active,
        'createdByUid': task.createdByUid,
        'createdByName': task.createdByName,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  static Map<String, dynamic> toUpdateMap(AcademicTask task) => {
        'title': task.title,
        'description': task.description,
        'courseCode': task.courseCode,
        'courseName': task.courseName,
        'taskType': task.taskType.wireName,
        'priority': task.priority.wireName,
        'majorId': task.majorId,
        'groupId': task.groupId,
        'academicYear': task.academicYear.wireName,
        'audienceKey': task.audienceKey,
        'dueAtMillis': task.dueAtMillis,
        'points': task.points,
        'instructorName': task.instructorName,
        'submissionMethod': task.submissionMethod,
        'attachments': _attachmentsToMaps(task.attachments),
        'active': task.active,
        'updatedAt': FieldValue.serverTimestamp(),
      };
}

abstract interface class TasksModel {
  Stream<List<AcademicTask>> observeTasksForStudent(UserProfile profile);
  Stream<List<AcademicTask>> observeDepartmentTasks(String departmentId);
  Stream<List<AcademicTask>> observeAllTasks();

  Future<void> toggleTaskCompleted({
    required String uid,
    required String taskId,
    required bool completed,
  });

  Future<String> saveTaskWithPolicy({
    required UserProfile actor,
    String? existingId,
    required String title,
    required String description,
    required String courseCode,
    required String courseName,
    required AcademicTaskType taskType,
    required TaskPriority priority,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    required int dueAtMillis,
    required int points,
    required String instructorName,
    required String submissionMethod,
    List<PostAttachment> attachments = const [],
    bool notifyAudience = true,
    void Function(UploadProgressState)? onUploadProgress,
  });

  Future<void> deleteTask({
    required UserProfile actor,
    required AcademicTask task,
  });
}

class FirestoreTasksModel implements TasksModel {
  FirestoreTasksModel({
    required this.db,
    required this.auditModel,
    required this.notificationDispatcher,
    this.cloudStorageModel,
    FirebaseAuth? auth,
  }) : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final AuditModel auditModel;
  final NotificationDispatcher notificationDispatcher;
  final CloudStorageModel? cloudStorageModel;
  final FirebaseAuth auth;

  String _requireUserId() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError(
        'User must be signed in with Google before accessing Firestore.',
      );
    }
    return uid;
  }

  static bool _isLocalFileRef(String ref) {
    final lower = ref.trim().toLowerCase();
    return lower.startsWith('file://') ||
        (lower.isNotEmpty &&
            !lower.startsWith('https://') &&
            !lower.startsWith('http://') &&
            !lower.startsWith('gs://'));
  }

  Stream<Map<String, int?>> _observeCompletedMap(String uid) {
    if (uid.trim().isEmpty) return Stream.value(const {});
    final path = 'users/$uid/completed_tasks';
    return db
        .collection('users')
        .doc(uid)
        .collection('completed_tasks')
        .snapshots()
        .map((snap) {
      final map = <String, int?>{};
      for (final doc in snap.docs) {
        final ts = doc.data()['completedAt'];
        map[doc.id] = ts is Timestamp ? ts.millisecondsSinceEpoch : null;
      }
      return map;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, path, auth: auth);
      }
      throw error;
    });
  }

  Stream<List<AcademicTask>> _combineWithCompletion(
    Stream<List<DocumentSnapshot<Map<String, dynamic>>>> docsStream,
    String uid,
  ) {
    final controller = StreamController<List<AcademicTask>>();
    List<DocumentSnapshot<Map<String, dynamic>>> latestDocs = const [];
    Map<String, int?> latestDone = const {};
    var hasDocs = false;
    var hasDone = false;

    void emit() {
      if (controller.isClosed || !hasDocs || !hasDone) return;
      final list = latestDocs
          .map(
            (doc) => TaskDtos.fromDoc(
              doc,
              completed: latestDone.containsKey(doc.id),
              completedAtMillis: latestDone[doc.id],
            ),
          )
          .toList()
        ..sort((a, b) {
          if (a.completed != b.completed) return a.completed ? 1 : -1;
          return a.dueAtMillis.compareTo(b.dueAtMillis);
        });
      controller.add(list);
    }

    final dSub = docsStream.listen(
      (docs) {
        latestDocs = docs;
        hasDocs = true;
        emit();
      },
      onError: (Object e) {
        if (!controller.isClosed) controller.addError(e);
      },
    );
    final cSub = _observeCompletedMap(uid).listen(
      (map) {
        latestDone = map;
        hasDone = true;
        emit();
      },
      onError: (Object _) {
        latestDone = const {};
        hasDone = true;
        emit();
      },
    );

    controller.onCancel = () async {
      await dSub.cancel();
      await cSub.cancel();
    };
    return controller.stream;
  }

  @override
  Stream<List<AcademicTask>> observeTasksForStudent(UserProfile profile) {
    final uid = auth.currentUser?.uid;
    final keys = profile.studentAudienceKeys();
    if (uid == null || uid.isEmpty || !profile.isApproved || keys.isEmpty) {
      return Stream.value(const []);
    }
    final docsStream = db
        .collection('tasks')
        .where('active', isEqualTo: true)
        .where('audienceKey', whereIn: keys)
        .snapshots()
        .map((s) => s.docs.cast<DocumentSnapshot<Map<String, dynamic>>>())
        .handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'tasks', auth: auth);
      }
      throw error;
    });
    return _combineWithCompletion(docsStream, uid);
  }

  @override
  Stream<List<AcademicTask>> observeDepartmentTasks(String departmentId) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }
    final docsStream = db
        .collection('tasks')
        .where('departmentId', isEqualTo: departmentId)
        .where('active', isEqualTo: true)
        .snapshots()
        .map((s) => s.docs.cast<DocumentSnapshot<Map<String, dynamic>>>())
        .handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'tasks', auth: auth);
      }
      throw error;
    });
    return _combineWithCompletion(docsStream, uid);
  }

  @override
  Stream<List<AcademicTask>> observeAllTasks() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    final docsStream = db
        .collection('tasks')
        .where('active', isEqualTo: true)
        .snapshots()
        .map((s) => s.docs.cast<DocumentSnapshot<Map<String, dynamic>>>())
        .handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'tasks', auth: auth);
      }
      throw error;
    });
    return _combineWithCompletion(docsStream, uid);
  }

  @override
  Future<void> toggleTaskCompleted({
    required String uid,
    required String taskId,
    required bool completed,
  }) async {
    if (uid.trim().isEmpty || taskId.trim().isEmpty) {
      throw ArgumentError('بيانات المهمة أو المستخدم غير مكتملة.');
    }
    final currentUid = _requireUserId();
    if (currentUid != uid) {
      throw StateError('Refusing cross-user task completion toggle.');
    }
    final ref = db
        .collection('users')
        .doc(currentUid)
        .collection('completed_tasks')
        .doc(taskId);
    if (completed) {
      await ref.set({
        'taskId': taskId,
        'completedAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.delete();
    }
  }

  @override
  Future<String> saveTaskWithPolicy({
    required UserProfile actor,
    String? existingId,
    required String title,
    required String description,
    required String courseCode,
    required String courseName,
    required AcademicTaskType taskType,
    required TaskPriority priority,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    required int dueAtMillis,
    required int points,
    required String instructorName,
    required String submissionMethod,
    List<PostAttachment> attachments = const [],
    bool notifyAudience = true,
    void Function(UploadProgressState)? onUploadProgress,
  }) async {
    final cleanCourseCode = courseCode.trim().toUpperCase();
    if (!actor.canManageCourse(departmentId, cleanCourseCode)) {
      throw StateError(
        actor.isFacultyMember
            ? 'يمكن لعضو هيئة التدريس إدارة مهام المقررات المسندة إليه فقط (${actor.assignedCourseCodes.join("، ")}).'
            : 'ليست لديك صلاحية إدارة مهام هذا القسم.',
      );
    }
    final cleanTitle = title.trim();
    final cleanDescription = description.trim();
    final cleanCourseName = courseName.trim();
    if (cleanTitle.length < 3 || cleanTitle.length > 180) {
      throw ArgumentError('عنوان المهمة يجب أن يكون بين 3 و180 حرفًا.');
    }
    if (cleanDescription.length < 5 || cleanDescription.length > 4000) {
      throw ArgumentError('تفاصيل المهمة يجب أن تكون بين 5 و4000 حرف.');
    }
    if (cleanCourseName.length < 2 || cleanCourseName.length > 120) {
      throw ArgumentError('يرجى إدخال اسم المقرر الدراسي (حرفان على الأقل).');
    }
    if (dueAtMillis <= 0) {
      throw ArgumentError('يرجى تحديد موعد استحقاق للمهمة.');
    }
    TaskAttachmentPolicy.validateAttachments(attachments);

    final uid = _requireUserId();
    final cleanPoints = points.clamp(0, 1000);
    final cleanGroupId = groupId.trim();
    final isNew = existingId == null || existingId.trim().isEmpty;
    final targetTaskId = isNew ? db.collection('tasks').doc().id : existingId;
    final audienceKey = AcademicPost.buildAudienceKey(
      departmentId: departmentId,
      majorId: majorId,
      academicYear: academicYear,
      groupId: cleanGroupId,
    );

    final localAttachments =
        attachments.where((a) => _isLocalFileRef(a.urlOrReference)).toList();
    final resolvedAttachments = <PostAttachment>[];
    if (localAttachments.isEmpty) {
      resolvedAttachments.addAll(attachments);
    } else {
      final storage = cloudStorageModel;
      if (storage == null) {
        throw StateError('خدمة التخزين السحابي غير متاحة.');
      }
      var uploaded = 0;
      for (final att in attachments) {
        if (!_isLocalFileRef(att.urlOrReference)) {
          resolvedAttachments.add(att);
          continue;
        }
        onUploadProgress?.call(
          UploadProgressState(
            isUploading: true,
            progress: uploaded / localAttachments.length,
            statusLabel:
                'جارٍ رفع المرفق (${uploaded + 1}/${localAttachments.length}): ${att.fileName}',
            completedFiles: uploaded,
            totalFiles: localAttachments.length,
          ),
        );
        final path = att.urlOrReference.startsWith('file://')
            ? Uri.parse(att.urlOrReference).toFilePath()
            : att.urlOrReference;
        final result = await storage.uploadTaskAttachment(
          localFile: File(path),
          departmentId: departmentId,
          taskId: targetTaskId,
          originalFileName: att.fileName,
          mimeType: att.mimeType,
          onProgress: (f) {
            onUploadProgress?.call(
              UploadProgressState(
                isUploading: true,
                progress: ((uploaded + f) / localAttachments.length)
                    .clamp(0.0, 1.0),
                statusLabel:
                    'جارٍ رفع المرفق (${uploaded + 1}/${localAttachments.length}): ${att.fileName}',
                completedFiles: uploaded,
                totalFiles: localAttachments.length,
              ),
            );
          },
        );
        uploaded++;
        resolvedAttachments.add(
          PostAttachment(
            fileName: att.fileName,
            mimeType: result.mimeType,
            sizeBytes: result.sizeBytes > 0 ? result.sizeBytes : 1,
            urlOrReference: result.downloadUrl,
          ),
        );
      }
    }

    final task = AcademicTask(
      id: targetTaskId,
      title: cleanTitle,
      description: cleanDescription,
      courseCode: cleanCourseCode,
      courseName: cleanCourseName,
      taskType: taskType,
      priority: priority,
      collegeId: collegeId,
      departmentId: departmentId,
      majorId: majorId,
      groupId: cleanGroupId,
      academicYear: academicYear,
      audienceKey: audienceKey,
      dueAtMillis: dueAtMillis,
      points: cleanPoints,
      instructorName: instructorName.trim(),
      submissionMethod: submissionMethod.trim(),
      attachments: resolvedAttachments,
      active: true,
      createdByUid: uid,
      createdByName: actor.displayName,
    );

    final ref = db.collection('tasks').doc(targetTaskId);
    if (isNew) {
      await ref.set(TaskDtos.toCreateMap(task));
    } else {
      await ref.update(TaskDtos.toUpdateMap(task));
    }

    await auditModel.recordLog(
      action: isNew ? 'TASK_CREATED' : 'TASK_UPDATED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: departmentId,
      targetType: 'TASK',
      targetId: targetTaskId,
      summary: '${isNew ? "إنشاء" : "تحديث"} مهمة: $cleanTitle ($cleanCourseName)',
      scope: audienceKey,
    );

    if (notifyAudience && isNew) {
      final snippet = cleanDescription.length > 120
          ? cleanDescription.substring(0, 120)
          : cleanDescription;
      await notificationDispatcher.createTargetedNotification(
        postId: targetTaskId,
        title: '${taskType.arabicLabel}: $cleanTitle',
        body: '$cleanCourseName — $snippet',
        category: PostCategory.task,
        departmentId: departmentId,
        majorId: majorId,
        groupId: cleanGroupId,
        academicYear: academicYear,
        createdByUid: actor.uid,
      );
    }

    return targetTaskId;
  }

  @override
  Future<void> deleteTask({
    required UserProfile actor,
    required AcademicTask task,
  }) async {
    if (!actor.canManageCourse(task.departmentId, task.courseCode)) {
      throw StateError('ليست لديك صلاحية حذف هذه المهمة.');
    }
    await db.collection('tasks').doc(task.id).update({
      'active': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await auditModel.recordLog(
      action: 'TASK_DELETED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: task.departmentId,
      targetType: 'TASK',
      targetId: task.id,
      summary: 'أرشفة/حذف المهمة: ${task.title}',
      scope: task.audienceKey,
    );
  }
}
