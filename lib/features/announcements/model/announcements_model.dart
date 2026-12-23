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

abstract final class PostDtos {
  static AcademicPost fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    final publishedAt = data['publishedAt'];
    final updatedAt = data['updatedAt'];
    final rawAttachments = (data['attachments'] as List?) ?? const [];

    return AcademicPost(
      id: doc.id,
      title: (data['title'] as String?) ?? '',
      content: (data['content'] as String?) ?? '',
      category: PostCategory.fromRaw(data['category'] as String?),
      status: PostStatus.fromRaw(data['status'] as String?),
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      majorId: (data['majorId'] as String?) ?? '',
      groupId: (data['groupId'] as String?) ?? '',
      academicYear: AcademicYear.fromRaw(data['academicYear'] as String?),
      audienceKey: (data['audienceKey'] as String?) ?? '',
      scope: AcademicPostScope.fromRaw(data['scope'] as String?),
      courseCode: (data['courseCode'] as String?) ?? '',
      isSharedCourse: (data['sharedCourse'] as bool?) ?? false,
      dueAtMillis: (data['dueAtMillis'] as num?)?.toInt(),
      courseName: data['courseName'] as String?,
      taskInstructions: data['taskInstructions'] as String?,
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
      notifyAudience: (data['notifyAudience'] as bool?) ?? true,
      pinned: (data['pinned'] as bool?) ?? false,
      announcementType:
          AnnouncementType.fromRaw(data['announcementType'] as String?),
      createdByUid: (data['createdByUid'] as String?) ?? '',
      createdByName: (data['createdByName'] as String?) ?? '',
      updatedByUid: (data['updatedByUid'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
      publishedAtMillis:
          publishedAt is Timestamp ? publishedAt.millisecondsSinceEpoch : null,
      updatedAtMillis:
          updatedAt is Timestamp ? updatedAt.millisecondsSinceEpoch : 0,
    );
  }

  static Map<String, dynamic> toCreateMap(AcademicPost post) {
    final map = <String, dynamic>{
      'title': post.title,
      'content': post.content,
      'category': post.category.wireName,
      'status': post.status.wireName,
      'collegeId': post.collegeId,
      'departmentId': post.departmentId,
      'majorId': post.majorId,
      'groupId': post.groupId,
      'academicYear': post.academicYear.wireName,
      'audienceKey': post.audienceKey,
      'scope': post.scope.wireName,
      'courseCode': post.courseCode,
      'sharedCourse': post.isSharedCourse,
      if (post.dueAtMillis != null) 'dueAtMillis': post.dueAtMillis,
      if (post.courseName != null) 'courseName': post.courseName,
      if (post.taskInstructions != null)
        'taskInstructions': post.taskInstructions,
      'attachments': post.attachments
          .map(
            (a) => {
              'fileName': a.fileName,
              'mimeType': a.mimeType,
              'sizeBytes': a.sizeBytes,
              'urlOrReference': a.urlOrReference,
            },
          )
          .toList(),
      'notifyAudience': post.notifyAudience,
      'pinned': post.pinned,
      'announcementType': post.announcementType.wireName,
      'createdByUid': post.createdByUid,
      'createdByName': post.createdByName,
      'updatedByUid': post.updatedByUid,
      'createdAt': FieldValue.serverTimestamp(),
      if (post.status == PostStatus.published)
        'publishedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    return map;
  }

  static Map<String, dynamic> toUpdateMap(AcademicPost post) {
    return <String, dynamic>{
      'title': post.title,
      'content': post.content,
      'category': post.category.wireName,
      'status': post.status.wireName,
      'majorId': post.majorId,
      'groupId': post.groupId,
      'academicYear': post.academicYear.wireName,
      'audienceKey': post.audienceKey,
      'courseCode': post.courseCode,
      'sharedCourse': post.isSharedCourse,
      if (post.dueAtMillis != null) 'dueAtMillis': post.dueAtMillis,
      if (post.courseName != null) 'courseName': post.courseName,
      if (post.taskInstructions != null)
        'taskInstructions': post.taskInstructions,
      'attachments': post.attachments
          .map(
            (a) => {
              'fileName': a.fileName,
              'mimeType': a.mimeType,
              'sizeBytes': a.sizeBytes,
              'urlOrReference': a.urlOrReference,
            },
          )
          .toList(),
      'notifyAudience': post.notifyAudience,
      'pinned': post.pinned,
      'announcementType': post.announcementType.wireName,
      'updatedByUid': post.updatedByUid,
      if (post.status == PostStatus.published && post.publishedAtMillis == null)
        'publishedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

abstract interface class AnnouncementsModel {
  Stream<List<AcademicPost>> observePublishedPostsForStudent(
    UserProfile profile,
  );
  Stream<List<AcademicPost>> observeDepartmentPosts(String departmentId);
  Stream<List<AcademicPost>> observeAllPosts();
  Stream<List<AcademicPost>> observeRecentAnnouncements(
    UserProfile profile, {
    String? managementDeptId,
  });
  Future<AcademicPost?> getPostById(String postId);

  Future<String> savePostWithPolicy({
    required UserProfile actor,
    AcademicPost? existingPost,
    required String title,
    required String content,
    required PostCategory category,
    required PostStatus status,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    int? dueAtMillis,
    String? courseName,
    String? taskInstructions,
    required List<PostAttachment> attachments,
    required bool notifyAudience,
    bool pinned = false,
    AnnouncementType announcementType = AnnouncementType.generalNews,
    AcademicPostScope scope = AcademicPostScope.department,
    String courseCode = '',
    bool isSharedCourse = false,
    void Function(UploadProgressState)? onUploadProgress,
  });

  Future<void> changePostStatus({
    required UserProfile actor,
    required AcademicPost post,
    required PostStatus newStatus,
    required bool sendNotificationOnPublish,
  });

  Future<void> toggleAnnouncementPin({
    required UserProfile actor,
    required AcademicPost post,
    required bool pinned,
  });
}

class FirestoreAnnouncementsModel implements AnnouncementsModel {
  FirestoreAnnouncementsModel({
    required this.db,
    required this.auditModel,
    required this.notificationDispatcher,
    required this.cloudStorageModel,
    FirebaseAuth? auth,
  }) : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final AuditModel auditModel;
  final NotificationDispatcher notificationDispatcher;
  final CloudStorageModel cloudStorageModel;
  final FirebaseAuth auth;

  static const Set<PostCategory> facultyAllowedPostCategories = {
    PostCategory.announcement,
    PostCategory.task,
    PostCategory.document,
  };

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

  @override
  Stream<List<AcademicPost>> observePublishedPostsForStudent(
    UserProfile profile,
  ) {
    final uid = auth.currentUser?.uid;
    final keys = profile.studentAudienceKeys();
    if (uid == null || uid.isEmpty || !profile.isApproved || keys.isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection('posts')
        .where('status', isEqualTo: PostStatus.published.wireName)
        .where('audienceKey', whereIn: keys)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(PostDtos.fromDoc).toList()
            ..sort(
              (a, b) => (b.publishedAtMillis ?? b.updatedAtMillis)
                  .compareTo(a.publishedAtMillis ?? a.updatedAtMillis),
            );
          return items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'posts',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Stream<List<AcademicPost>> observeDepartmentPosts(String departmentId) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection('posts')
        .where('departmentId', isEqualTo: departmentId)
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(PostDtos.fromDoc).toList()
            ..sort((a, b) => b.updatedAtMillis.compareTo(a.updatedAtMillis));
          return items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'posts',
                auth: auth);
          }
          throw error;
        });
  }

  Stream<List<AcademicPost>> _observePublishedUniversityPosts() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return db
        .collection('posts')
        .where('status', isEqualTo: PostStatus.published.wireName)
        .where('audienceKey', isEqualTo: AcademicPost.universityAudienceKey)
        .snapshots()
        .map((snap) => snap.docs.map(PostDtos.fromDoc).toList())
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'posts',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Stream<List<AcademicPost>> observeAllPosts() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return db.collection('posts').snapshots().map((snap) {
      final items = snap.docs.map(PostDtos.fromDoc).toList()
        ..sort((a, b) => b.updatedAtMillis.compareTo(a.updatedAtMillis));
      return items;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'posts', auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<AcademicPost>> observeRecentAnnouncements(
    UserProfile profile, {
    String? managementDeptId,
  }) {
    Stream<List<AcademicPost>> baseStream;
    if (profile.isSystemAdmin) {
      baseStream = observeAllPosts();
    } else if (profile.isDepartmentHead ||
        profile.isDean ||
        profile.isFacultyMember) {
      final targetDept = (managementDeptId != null &&
              profile.assignedDepartmentIds.contains(managementDeptId))
          ? managementDeptId
          : (profile.assignedDepartmentIds.isNotEmpty
              ? profile.assignedDepartmentIds.first
              : '');
      if (targetDept.isEmpty) {
        baseStream = _observePublishedUniversityPosts();
      } else {
        final merged = StreamController<List<AcademicPost>>();
        List<AcademicPost> deptPosts = const [];
        List<AcademicPost> uniPosts = const [];
        var hasDept = false;
        var hasUni = false;

        void emit() {
          if (merged.isClosed || !hasDept) return;
          final visibleDept = profile.isFacultyMember
              ? deptPosts
                  .where(
                    (p) =>
                        p.status == PostStatus.published ||
                        profile.canManageCourse(p.departmentId, p.courseCode),
                  )
                  .toList()
              : deptPosts;
          final seen = <String>{};
          final combined = <AcademicPost>[];
          for (final p in [...visibleDept, if (hasUni) ...uniPosts]) {
            if (seen.add(p.id)) combined.add(p);
          }
          merged.add(combined);
        }

        final dSub = observeDepartmentPosts(targetDept).listen(
          (list) {
            deptPosts = list;
            hasDept = true;
            emit();
          },
          onError: (Object e) {
            if (!merged.isClosed) merged.addError(e);
          },
        );
        final uSub = _observePublishedUniversityPosts().listen(
          (list) {
            uniPosts = list;
            hasUni = true;
            emit();
          },
          onError: (Object _) {
            uniPosts = const [];
            hasUni = true;
            emit();
          },
        );
        merged.onCancel = () async {
          await dSub.cancel();
          await uSub.cancel();
        };
        baseStream = merged.stream;
      }
    } else {
      baseStream = observePublishedPostsForStudent(profile);
    }

    return baseStream.map((posts) {
      final anns = posts
          .where((p) => p.category == PostCategory.announcement)
          .toList()
        ..sort((a, b) {
          if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
          return (b.publishedAtMillis ?? b.updatedAtMillis)
              .compareTo(a.publishedAtMillis ?? a.updatedAtMillis);
        });
      return anns;
    });
  }

  @override
  Future<AcademicPost?> getPostById(String postId) async {
    if (postId.trim().isEmpty) return null;
    try {
      _requireUserId();
      final snap = await db.collection('posts').doc(postId).get();
      return snap.exists ? PostDtos.fromDoc(snap) : null;
    } catch (e) {
      handleFirestoreError(e, OperationType.get, 'posts/$postId', auth: auth);
      rethrow;
    }
  }

  @override
  Future<String> savePostWithPolicy({
    required UserProfile actor,
    AcademicPost? existingPost,
    required String title,
    required String content,
    required PostCategory category,
    required PostStatus status,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    int? dueAtMillis,
    String? courseName,
    String? taskInstructions,
    required List<PostAttachment> attachments,
    required bool notifyAudience,
    bool pinned = false,
    AnnouncementType announcementType = AnnouncementType.generalNews,
    AcademicPostScope scope = AcademicPostScope.department,
    String courseCode = '',
    bool isSharedCourse = false,
    void Function(UploadProgressState)? onUploadProgress,
  }) async {
    final localAttachments =
        attachments.where((a) => _isLocalFileRef(a.urlOrReference)).toList();
    if (localAttachments.isEmpty) {
      return _persistValidatedPost(
        actor: actor,
        existingPostId: existingPost?.id,
        title: title,
        content: content,
        category: category,
        status: status,
        collegeId: collegeId,
        departmentId: departmentId,
        majorId: majorId,
        groupId: groupId,
        academicYear: academicYear,
        dueAtMillis: dueAtMillis,
        courseName: courseName,
        taskInstructions: taskInstructions,
        attachments: attachments,
        notifyAudience: notifyAudience,
        pinned: pinned,
        announcementType: announcementType,
        scope: scope,
        courseCode: courseCode,
        isSharedCourse: isSharedCourse,
        existingCreatedByUid: existingPost?.createdByUid,
        existingCreatedByName: existingPost?.createdByName,
        existingCreatedAtMillis: existingPost?.createdAtMillis ?? 0,
        existingPublishedAtMillis: existingPost?.publishedAtMillis,
      );
    }

    _validateAttachments(attachments);

    final effectiveDeptId =
        scope == AcademicPostScope.university ? '' : departmentId;
    final cloudOnlyAttachments = attachments
        .where((a) => !_isLocalFileRef(a.urlOrReference))
        .toList();

    final createdNewDraft =
        existingPost == null || existingPost.id.trim().isEmpty;
    final targetPostId = !createdNewDraft
        ? existingPost.id
        : await _persistValidatedPost(
            actor: actor,
            existingPostId: null,
            title: title,
            content: content,
            category: category,
            status: PostStatus.draft,
            collegeId: collegeId,
            departmentId: departmentId,
            majorId: majorId,
            groupId: groupId,
            academicYear: academicYear,
            dueAtMillis: dueAtMillis,
            courseName: courseName,
            taskInstructions: taskInstructions,
            attachments: cloudOnlyAttachments,
            notifyAudience: false,
            pinned: pinned,
            announcementType: announcementType,
            scope: scope,
            courseCode: courseCode,
            isSharedCourse: isSharedCourse,
            recordAudit: false,
          );

    final totalFiles = localAttachments.length;
    var uploadedCount = 0;
    final resolved = <PostAttachment>[];

    for (final att in attachments) {
      if (!_isLocalFileRef(att.urlOrReference)) {
        resolved.add(att);
        continue;
      }
      final fileNo = uploadedCount + 1;
      onUploadProgress?.call(
        UploadProgressState(
          isUploading: true,
          progress: (uploadedCount / totalFiles).clamp(0.0, 1.0),
          statusLabel:
              'جارٍ رفع المرفق ($fileNo من $totalFiles): ${att.fileName}',
          completedFiles: uploadedCount,
          totalFiles: totalFiles,
        ),
      );
      final filePath = att.urlOrReference.startsWith('file://')
          ? Uri.parse(att.urlOrReference).toFilePath()
          : att.urlOrReference;
      try {
        final uploaded = await cloudStorageModel.uploadPostAttachment(
          localFile: File(filePath),
          scope: scope,
          departmentId: effectiveDeptId,
          postId: targetPostId,
          originalFileName: att.fileName,
          mimeType: att.mimeType,
          onProgress: (fraction) {
            final overall =
                ((uploadedCount + fraction) / totalFiles).clamp(0.0, 1.0);
            onUploadProgress?.call(
              UploadProgressState(
                isUploading: true,
                progress: overall,
                statusLabel:
                    'جارٍ رفع المرفق ($fileNo من $totalFiles): ${att.fileName}',
                completedFiles: uploadedCount,
                totalFiles: totalFiles,
              ),
            );
          },
        );
        uploadedCount++;
        resolved.add(
          PostAttachment(
            fileName: att.fileName,
            mimeType: uploaded.mimeType,
            sizeBytes: uploaded.sizeBytes > 0 ? uploaded.sizeBytes : 1,
            urlOrReference: uploaded.downloadUrl,
          ),
        );
      } catch (e) {
        final msg = createdNewDraft
            ? 'تعذر رفع المرفق «${att.fileName}»: $e. تم حفظ النص كمسودة.'
            : 'تعذر رفع المرفق «${att.fileName}»: $e.';
        throw StateError(msg);
      }
    }

    return _persistValidatedPost(
      actor: actor,
      existingPostId: targetPostId,
      title: title,
      content: content,
      category: category,
      status: status,
      collegeId: collegeId,
      departmentId: departmentId,
      majorId: majorId,
      groupId: groupId,
      academicYear: academicYear,
      dueAtMillis: dueAtMillis,
      courseName: courseName,
      taskInstructions: taskInstructions,
      attachments: resolved,
      notifyAudience: notifyAudience,
      pinned: pinned,
      announcementType: announcementType,
      scope: scope,
      courseCode: courseCode,
      isSharedCourse: isSharedCourse,
      existingCreatedByUid: existingPost?.createdByUid ?? actor.uid,
      existingCreatedByName: existingPost?.createdByName ?? actor.displayName,
      existingCreatedAtMillis: existingPost?.createdAtMillis ?? 0,
      existingPublishedAtMillis: existingPost?.publishedAtMillis,
    );
  }

  void _validateAttachments(List<PostAttachment> attachments) {
    if (attachments.length > AcademicPost.maxAttachments) {
      throw ArgumentError(
        'الحد الأقصى للمرفقات هو ${AcademicPost.maxAttachments} ملفات.',
      );
    }
    for (final att in attachments) {
      if (att.sizeBytes > AcademicPost.maxAttachmentSizeBytes) {
        throw ArgumentError(
          'الملف ${att.fileName} يتجاوز الحد الأقصى المسموح (10 م.ب).',
        );
      }
      if (!AcademicPost.allowedMimeTypes.contains(att.mimeType) &&
          !att.mimeType.startsWith('image/')) {
        throw ArgumentError('نوع الملف ${att.fileName} غير مسموح به.');
      }
    }
  }

  Future<String> _persistValidatedPost({
    required UserProfile actor,
    String? existingPostId,
    required String title,
    required String content,
    required PostCategory category,
    required PostStatus status,
    required String collegeId,
    required String departmentId,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    int? dueAtMillis,
    String? courseName,
    String? taskInstructions,
    required List<PostAttachment> attachments,
    required bool notifyAudience,
    required bool pinned,
    required AnnouncementType announcementType,
    required AcademicPostScope scope,
    required String courseCode,
    required bool isSharedCourse,
    String? existingCreatedByUid,
    String? existingCreatedByName,
    int existingCreatedAtMillis = 0,
    int? existingPublishedAtMillis,
    bool recordAudit = true,
  }) async {
    final cleanCourseCode = courseCode.trim().toUpperCase();
    if (scope == AcademicPostScope.university) {
      if (!actor.isSystemAdmin) {
        throw StateError('النشر على مستوى الجامعة متاح لمشرف النظام فقط.');
      }
      if (category != PostCategory.announcement &&
          category != PostCategory.document &&
          category != PostCategory.regulation) {
        throw ArgumentError(
          'إعلانات وتعاميم الجامعة تدعم الإعلانات والمستندات واللوائح فقط.',
        );
      }
    } else {
      final isDeptStaff = actor.canManageDepartmentContentIn(departmentId);
      final isAuthFaculty = actor.isFacultyMember &&
          facultyAllowedPostCategories.contains(category) &&
          actor.canManageCourse(departmentId, cleanCourseCode);
      if (!isDeptStaff && !isAuthFaculty) {
        throw StateError(
          actor.isFacultyMember
              ? 'يمكن لعضو هيئة التدريس النشر فقط للمقررات المسندة إليه (${actor.assignedCourseCodes.join("، ")}).'
              : 'ليست لديك صلاحية النشر في هذا القسم.',
        );
      }
    }

    final trimmedTitle = title.trim();
    final trimmedContent = content.trim();
    if (trimmedTitle.length < 3 || trimmedTitle.length > 180) {
      throw ArgumentError('عنوان المنشور يجب أن يكون بين 3 و180 حرفًا.');
    }
    if (trimmedContent.length < 5 || trimmedContent.length > 8000) {
      throw ArgumentError('محتوى المنشور يجب أن يكون بين 5 و8000 حرف.');
    }
    if (scope == AcademicPostScope.department &&
        (collegeId.trim().isEmpty || departmentId.trim().isEmpty)) {
      throw ArgumentError('يرجى تحديد الكلية والقسم المستهدفين.');
    }
    if (category == PostCategory.task && dueAtMillis == null) {
      throw ArgumentError('يجب تحديد موعد استحقاق للمهمة.');
    }
    _validateAttachments(attachments);

    final effectiveCollegeId =
        scope == AcademicPostScope.university ? '' : collegeId;
    final effectiveDeptId =
        scope == AcademicPostScope.university ? '' : departmentId;
    final effectiveMajorId =
        (scope == AcademicPostScope.university || isSharedCourse)
            ? ''
            : majorId;
    final effectiveGroupId =
        (scope == AcademicPostScope.university || isSharedCourse)
            ? ''
            : groupId.trim();
    final effectiveYear =
        scope == AcademicPostScope.university ? AcademicYear.all : academicYear;

    final isNew = existingPostId == null || existingPostId.trim().isEmpty;
    final audienceKey = AcademicPost.buildAudienceKey(
      departmentId: effectiveDeptId,
      majorId: effectiveMajorId,
      academicYear: effectiveYear,
      groupId: effectiveGroupId,
      scope: scope,
    );

    final post = AcademicPost(
      id: existingPostId ?? '',
      title: trimmedTitle,
      content: trimmedContent,
      category: category,
      status: status,
      collegeId: effectiveCollegeId,
      departmentId: effectiveDeptId,
      majorId: effectiveMajorId,
      groupId: effectiveGroupId,
      academicYear: effectiveYear,
      audienceKey: audienceKey,
      scope: scope,
      courseCode: cleanCourseCode,
      isSharedCourse: isSharedCourse && scope == AcademicPostScope.department,
      dueAtMillis: category == PostCategory.task ? dueAtMillis : null,
      courseName:
          (courseName?.trim().isNotEmpty ?? false) ? courseName!.trim() : null,
      taskInstructions: (taskInstructions?.trim().isNotEmpty ?? false)
          ? taskInstructions!.trim()
          : null,
      attachments: attachments,
      notifyAudience: notifyAudience,
      pinned: category == PostCategory.announcement ? pinned : false,
      announcementType: category == PostCategory.announcement
          ? announcementType
          : AnnouncementType.generalNews,
      createdByUid: existingCreatedByUid ?? actor.uid,
      createdByName: existingCreatedByName ?? actor.displayName,
      updatedByUid: actor.uid,
      createdAtMillis: existingCreatedAtMillis,
      publishedAtMillis: status == PostStatus.published
          ? (existingPublishedAtMillis ?? DateTime.now().millisecondsSinceEpoch)
          : existingPublishedAtMillis,
      updatedAtMillis: DateTime.now().millisecondsSinceEpoch,
    );

    final savedId = await _savePostDocument(post, isNew: isNew);
    final auditDept = effectiveDeptId.isEmpty ? 'SYSTEM' : effectiveDeptId;
    if (recordAudit) {
      await auditModel.recordLog(
        action: isNew
            ? 'POST_CREATED_${status.wireName}'
            : 'POST_UPDATED_${status.wireName}',
        actorUid: actor.uid,
        actorName: actor.displayName,
        departmentId: auditDept,
        targetType: 'POST',
        targetId: savedId,
        summary:
            '${isNew ? "إنشاء" : "تحديث"} ${category.arabicLabel}: $trimmedTitle (${status.arabicLabel})',
        scope: audienceKey,
      );
    }

    if (status == PostStatus.published && notifyAudience) {
      final snippet = trimmedContent.length > 140
          ? trimmedContent.substring(0, 140)
          : trimmedContent;
      await notificationDispatcher.createTargetedNotification(
        postId: savedId,
        title: '${category.arabicLabel}: $trimmedTitle',
        body: snippet,
        category: category,
        departmentId: effectiveDeptId,
        majorId: effectiveMajorId,
        groupId: effectiveGroupId,
        academicYear: effectiveYear,
        createdByUid: actor.uid,
        scope: scope,
      );
    }
    return savedId;
  }

  Future<String> _savePostDocument(
    AcademicPost post, {
    required bool isNew,
  }) async {
    final docRef = (isNew || post.id.trim().isEmpty)
        ? db.collection('posts').doc()
        : db.collection('posts').doc(post.id);
    try {
      final uid = _requireUserId();
      if (isNew || post.id.trim().isEmpty) {
        await docRef.set(
          PostDtos.toCreateMap(
            AcademicPost(
              id: docRef.id,
              title: post.title,
              content: post.content,
              category: post.category,
              status: post.status,
              collegeId: post.collegeId,
              departmentId: post.departmentId,
              majorId: post.majorId,
              groupId: post.groupId,
              academicYear: post.academicYear,
              audienceKey: post.audienceKey,
              scope: post.scope,
              courseCode: post.courseCode,
              isSharedCourse: post.isSharedCourse,
              dueAtMillis: post.dueAtMillis,
              courseName: post.courseName,
              taskInstructions: post.taskInstructions,
              attachments: post.attachments,
              notifyAudience: post.notifyAudience,
              pinned: post.pinned,
              announcementType: post.announcementType,
              createdByUid: uid,
              createdByName: post.createdByName,
              updatedByUid: uid,
            ),
          ),
        );
      } else {
        await docRef.update(
          PostDtos.toUpdateMap(
            AcademicPost(
              id: post.id,
              title: post.title,
              content: post.content,
              category: post.category,
              status: post.status,
              collegeId: post.collegeId,
              departmentId: post.departmentId,
              majorId: post.majorId,
              groupId: post.groupId,
              academicYear: post.academicYear,
              audienceKey: post.audienceKey,
              scope: post.scope,
              courseCode: post.courseCode,
              isSharedCourse: post.isSharedCourse,
              dueAtMillis: post.dueAtMillis,
              courseName: post.courseName,
              taskInstructions: post.taskInstructions,
              attachments: post.attachments,
              notifyAudience: post.notifyAudience,
              pinned: post.pinned,
              announcementType: post.announcementType,
              createdByUid: post.createdByUid,
              createdByName: post.createdByName,
              updatedByUid: uid,
              publishedAtMillis: post.publishedAtMillis,
            ),
          ),
        );
      }
      return docRef.id;
    } catch (e) {
      handleFirestoreError(
        e,
        isNew ? OperationType.create : OperationType.update,
        docRef.path,
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> changePostStatus({
    required UserProfile actor,
    required AcademicPost post,
    required PostStatus newStatus,
    required bool sendNotificationOnPublish,
  }) async {
    final allowed = (post.scope == AcademicPostScope.university ||
            post.departmentId.trim().isEmpty)
        ? actor.isSystemAdmin
        : (actor.canManageDepartmentContentIn(post.departmentId) ||
            (actor.isFacultyMember &&
                facultyAllowedPostCategories.contains(post.category) &&
                actor.canManageCourse(post.departmentId, post.courseCode)));
    if (!allowed) {
      throw StateError('ليست لديك صلاحية تعديل حالة هذا المنشور.');
    }
    final uid = _requireUserId();
    if (uid != actor.uid) throw StateError('Actor UID mismatch.');
    final updates = <String, dynamic>{
      'status': newStatus.wireName,
      'updatedByUid': uid,
      'updatedAt': FieldValue.serverTimestamp(),
      if (newStatus == PostStatus.published)
        'publishedAt': FieldValue.serverTimestamp(),
    };
    await db.collection('posts').doc(post.id).update(updates);
    await auditModel.recordLog(
      action: 'POST_STATUS_${newStatus.wireName}',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: post.departmentId.trim().isEmpty ? 'SYSTEM' : post.departmentId,
      targetType: 'POST',
      targetId: post.id,
      summary: 'تغيير حالة «${post.title}» إلى ${newStatus.arabicLabel}',
      scope: post.audienceKey,
    );
    if (newStatus == PostStatus.published && sendNotificationOnPublish) {
      final snippet = post.content.length > 140
          ? post.content.substring(0, 140)
          : post.content;
      await notificationDispatcher.createTargetedNotification(
        postId: post.id,
        title: '${post.category.arabicLabel}: ${post.title}',
        body: snippet,
        category: post.category,
        departmentId: post.departmentId,
        majorId: post.majorId,
        groupId: post.groupId,
        academicYear: post.academicYear,
        createdByUid: actor.uid,
        scope: post.scope,
      );
    }
  }

  @override
  Future<void> toggleAnnouncementPin({
    required UserProfile actor,
    required AcademicPost post,
    required bool pinned,
  }) async {
    final allowed = (post.scope == AcademicPostScope.university ||
            post.departmentId.trim().isEmpty)
        ? actor.isSystemAdmin
        : (actor.canManageDepartmentContentIn(post.departmentId) ||
            (actor.isFacultyMember &&
                post.category == PostCategory.announcement &&
                actor.canManageCourse(post.departmentId, post.courseCode)));
    if (!allowed) {
      throw StateError('ليست لديك صلاحية تثبيت أو إلغاء تثبيت هذا الإعلان.');
    }
    final uid = _requireUserId();
    if (uid != actor.uid) throw StateError('Actor UID mismatch.');
    await db.collection('posts').doc(post.id).update({
      'pinned': pinned,
      'updatedByUid': uid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await auditModel.recordLog(
      action: pinned ? 'POST_PINNED' : 'POST_UNPINNED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: post.departmentId.trim().isEmpty ? 'SYSTEM' : post.departmentId,
      targetType: 'POST',
      targetId: post.id,
      summary: '${pinned ? "تثبيت" : "إلغاء تثبيت"} الإعلان «${post.title}»',
      scope: post.audienceKey,
    );
  }
}
