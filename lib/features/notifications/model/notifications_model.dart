import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/config/firestore_error_handler.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/notification_and_audit_models.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/notifications/notification_dispatcher.dart';

abstract final class NotificationDtos {
  static TargetedNotification notificationFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    required bool isRead,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    return TargetedNotification(
      id: doc.id,
      postId: (data['postId'] as String?) ?? '',
      title: (data['title'] as String?) ?? '',
      body: (data['body'] as String?) ?? '',
      category: PostCategory.fromRaw(data['category'] as String?),
      departmentId: (data['departmentId'] as String?) ?? '',
      groupId: (data['groupId'] as String?) ?? '',
      audienceKey: (data['audienceKey'] as String?) ?? '',
      createdByUid: (data['createdByUid'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
      isRead: isRead,
    );
  }

  static NotificationDispatchLog dispatchLogFromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    return NotificationDispatchLog(
      id: doc.id,
      notificationId: (data['notificationId'] as String?) ?? '',
      postId: (data['postId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      groupId: (data['groupId'] as String?) ?? '',
      audienceKey: (data['audienceKey'] as String?) ?? '',
      targetedCount: (data['targetedCount'] as num?)?.toInt() ?? 0,
      successCount: (data['successCount'] as num?)?.toInt() ?? 0,
      failureCount: (data['failureCount'] as num?)?.toInt() ?? 0,
      summary: (data['summary'] as String?) ?? '',
      dispatchedByUid: (data['dispatchedByUid'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
    );
  }
}

abstract interface class NotificationsModel implements NotificationDispatcher {
  Stream<List<TargetedNotification>> observeNotificationsForStudent(
    UserProfile profile,
  );
  Stream<List<TargetedNotification>> observeDepartmentNotifications(
    String departmentId,
  );
  Stream<List<TargetedNotification>> observeAllNotifications();
  Stream<Set<String>> observeReadNotificationIds(String uid);
  Stream<List<NotificationDispatchLog>> observeNotificationDispatches(
    String? departmentId,
  );
  Future<void> markNotificationRead(String uid, String notificationId);
}

class FirestoreNotificationsModel implements NotificationsModel {
  FirestoreNotificationsModel({required this.db, FirebaseAuth? auth})
      : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final FirebaseAuth auth;

  static String _trunc(String raw, int maxLen) =>
      raw.length > maxLen ? raw.substring(0, maxLen) : raw;

  String _requireUserId() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError(
        'User must be signed in with Google before accessing Firestore.',
      );
    }
    return uid;
  }

  Stream<List<TargetedNotification>> _combineWithReadIds(
    Stream<List<DocumentSnapshot<Map<String, dynamic>>>> docsStream,
    String uid,
  ) {
    final controller = StreamController<List<TargetedNotification>>();
    List<DocumentSnapshot<Map<String, dynamic>>> latestDocs = const [];
    Set<String> latestRead = const {};
    var hasDocs = false;
    var hasRead = false;

    void emit() {
      if (controller.isClosed || !hasDocs || !hasRead) return;
      final seen = <String>{};
      final items = <TargetedNotification>[];
      for (final doc in latestDocs) {
        if (!seen.add(doc.id)) continue;
        items.add(
          NotificationDtos.notificationFromDoc(
            doc,
            isRead: latestRead.contains(doc.id),
          ),
        );
      }
      items.sort((a, b) => b.createdAtMillis.compareTo(a.createdAtMillis));
      controller.add(items);
    }

    final docSub = docsStream.listen(
      (docs) {
        latestDocs = docs;
        hasDocs = true;
        emit();
      },
      onError: (Object error) {
        if (!controller.isClosed) controller.addError(error);
      },
    );

    final readSub = observeReadNotificationIds(uid).listen(
      (ids) {
        latestRead = ids;
        hasRead = true;
        emit();
      },
      onError: (Object error) {
        latestRead = const {};
        hasRead = true;
        emit();
      },
    );

    controller.onCancel = () async {
      await docSub.cancel();
      await readSub.cancel();
    };

    return controller.stream;
  }

  @override
  Stream<List<TargetedNotification>> observeNotificationsForStudent(
    UserProfile profile,
  ) {
    final uid = auth.currentUser?.uid;
    final keys = profile.studentAudienceKeys();
    if (uid == null || uid.isEmpty || !profile.isApproved || keys.isEmpty) {
      return Stream.value(const []);
    }
    final docsStream = db
        .collection('notifications')
        .where('audienceKey', whereIn: keys)
        .snapshots()
        .map((snap) => snap.docs.cast<DocumentSnapshot<Map<String, dynamic>>>())
        .handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'notifications',
            auth: auth);
      }
      throw error;
    });
    return _combineWithReadIds(docsStream, uid);
  }

  @override
  Stream<List<TargetedNotification>> observeDepartmentNotifications(
    String departmentId,
  ) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }

    final merged = StreamController<List<DocumentSnapshot<Map<String, dynamic>>>>();
    List<DocumentSnapshot<Map<String, dynamic>>> deptDocs = const [];
    List<DocumentSnapshot<Map<String, dynamic>>> uniDocs = const [];
    var hasDept = false;
    var hasUni = false;

    void emitMerged() {
      if (merged.isClosed || !hasDept) return;
      merged.add([...deptDocs, if (hasUni) ...uniDocs]);
    }

    final deptSub = db
        .collection('notifications')
        .where('departmentId', isEqualTo: departmentId)
        .snapshots()
        .listen(
      (snap) {
        deptDocs = snap.docs;
        hasDept = true;
        emitMerged();
      },
      onError: (Object error) {
        if (auth.currentUser?.uid == uid) {
          handleFirestoreError(error, OperationType.list, 'notifications',
              auth: auth);
        }
        if (!merged.isClosed) merged.addError(error);
      },
    );

    final uniSub = db
        .collection('notifications')
        .where('audienceKey', isEqualTo: AcademicPost.universityAudienceKey)
        .snapshots()
        .listen(
      (snap) {
        uniDocs = snap.docs;
        hasUni = true;
        emitMerged();
      },
      onError: (Object _) {
        uniDocs = const [];
        hasUni = true;
        emitMerged();
      },
    );

    merged.onCancel = () async {
      await deptSub.cancel();
      await uniSub.cancel();
    };

    return _combineWithReadIds(merged.stream, uid);
  }

  @override
  Stream<List<TargetedNotification>> observeAllNotifications() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    final docsStream = db
        .collection('notifications')
        .snapshots()
        .map((snap) => snap.docs.cast<DocumentSnapshot<Map<String, dynamic>>>())
        .handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'notifications',
            auth: auth);
      }
      throw error;
    });
    return _combineWithReadIds(docsStream, uid);
  }

  @override
  Stream<Set<String>> observeReadNotificationIds(String uid) {
    if (uid.trim().isEmpty) return Stream.value(const {});
    final path = 'users/$uid/read_notifications';
    return db
        .collection('users')
        .doc(uid)
        .collection('read_notifications')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet())
        .handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, path, auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<NotificationDispatchLog>> observeNotificationDispatches(
    String? departmentId,
  ) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    final Query<Map<String, dynamic>> query =
        (departmentId == null || departmentId.trim().isEmpty)
            ? db.collection('notification_dispatches')
            : db
                .collection('notification_dispatches')
                .where('departmentId', isEqualTo: departmentId);

    return query.snapshots().map((snap) {
      final items = snap.docs.map(NotificationDtos.dispatchLogFromDoc).toList()
        ..sort((a, b) => b.createdAtMillis.compareTo(a.createdAtMillis));
      return items;
    }).handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(
          error,
          OperationType.list,
          'notification_dispatches',
          auth: auth,
        );
      }
      throw error;
    });
  }

  @override
  Future<String> createTargetedNotification({
    required String postId,
    required String title,
    required String body,
    required PostCategory category,
    required String departmentId,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required String createdByUid,
    AcademicPostScope scope = AcademicPostScope.department,
  }) async {
    try {
      final uid = _requireUserId();
      if (uid != createdByUid) {
        throw StateError('Creator UID mismatch.');
      }
      final effectiveDeptId =
          scope == AcademicPostScope.university ? '' : departmentId;
      final audienceKey = AcademicPost.buildAudienceKey(
        departmentId: effectiveDeptId,
        majorId: scope == AcademicPostScope.university ? '' : majorId,
        academicYear:
            scope == AcademicPostScope.university ? AcademicYear.all : academicYear,
        groupId: scope == AcademicPostScope.university ? '' : groupId,
        scope: scope,
      );
      final ref = db.collection('notifications').doc();
      await ref.set({
        'postId': postId,
        'title': _trunc(title, 180),
        'body': _trunc(body, 400),
        'category': category.wireName,
        'departmentId': effectiveDeptId,
        'groupId': scope == AcademicPostScope.university ? '' : groupId,
        'audienceKey': audienceKey,
        'createdByUid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return ref.id;
    } catch (e) {
      handleFirestoreError(e, OperationType.create, 'notifications',
          auth: auth);
      rethrow;
    }
  }

  @override
  Future<void> recordNotificationDispatchLog(
    NotificationDispatchLog log,
  ) async {
    try {
      final uid = _requireUserId();
      if (uid != log.dispatchedByUid) {
        throw StateError('Dispatcher UID mismatch.');
      }
      final ref = log.id.trim().isEmpty
          ? db.collection('notification_dispatches').doc()
          : db.collection('notification_dispatches').doc(log.id);
      await ref.set({
        'notificationId': log.notificationId,
        'postId': log.postId,
        'departmentId': log.departmentId,
        'groupId': log.groupId,
        'audienceKey': log.audienceKey,
        'targetedCount': log.targetedCount,
        'successCount': log.successCount,
        'failureCount': log.failureCount,
        'summary': _trunc(log.summary, 400),
        'dispatchedByUid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      handleFirestoreError(
        e,
        OperationType.create,
        'notification_dispatches',
        auth: auth,
      );
      rethrow;
    }
  }

  @override
  Future<void> markNotificationRead(String uid, String notificationId) async {
    final path = 'users/$uid/read_notifications/$notificationId';
    try {
      final currentUid = _requireUserId();
      if (currentUid != uid) {
        throw StateError('Refusing cross-user notification read mark.');
      }
      await db
          .collection('users')
          .doc(uid)
          .collection('read_notifications')
          .doc(notificationId)
          .set({'readAt': FieldValue.serverTimestamp()});
    } catch (e) {
      handleFirestoreError(e, OperationType.write, path, auth: auth);
      rethrow;
    }
  }
}
