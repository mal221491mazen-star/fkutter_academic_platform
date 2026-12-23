import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/firestore_error_handler.dart';
import '../model/notification_and_audit_models.dart';

/// DTO mapper for `audit_logs` Firestore documents.
abstract final class AuditLogDto {
  static AuditLogEntry fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    return AuditLogEntry(
      id: doc.id,
      action: (data['action'] as String?) ?? '',
      actorUid: (data['actorUid'] as String?) ?? '',
      actorName: (data['actorName'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      targetType: (data['targetType'] as String?) ?? '',
      targetId: (data['targetId'] as String?) ?? '',
      summary: (data['summary'] as String?) ?? '',
      outcome: (data['outcome'] as String?) ?? 'SUCCESS',
      scope: (data['scope'] as String?) ?? '',
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
    );
  }
}

abstract interface class AuditModel {
  Stream<List<AuditLogEntry>> observeAuditLogs(String? departmentId);

  Future<void> recordLog({
    required String action,
    required String actorUid,
    required String actorName,
    required String departmentId,
    required String targetType,
    required String targetId,
    required String summary,
    String outcome = 'SUCCESS',
    String scope = '',
  });
}

class FirestoreAuditModel implements AuditModel {
  FirestoreAuditModel({required this.db, FirebaseAuth? auth})
      : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final FirebaseAuth auth;

  static String _trunc(String raw, int maxLen) =>
      raw.length > maxLen ? raw.substring(0, maxLen) : raw;

  @override
  Stream<List<AuditLogEntry>> observeAuditLogs(String? departmentId) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.value(const []);
    }
    final Query<Map<String, dynamic>> query =
        (departmentId == null || departmentId.trim().isEmpty)
            ? db.collection('audit_logs')
            : db
                .collection('audit_logs')
                .where('departmentId', isEqualTo: departmentId);

    return query
        .snapshots()
        .map((snap) {
          final items = snap.docs.map(AuditLogDto.fromDoc).toList()
            ..sort((a, b) => b.createdAtMillis.compareTo(a.createdAtMillis));
          return items;
        })
        .handleError((Object error) {
          if (auth.currentUser?.uid == uid) {
            handleFirestoreError(error, OperationType.list, 'audit_logs',
                auth: auth);
          }
          throw error;
        });
  }

  @override
  Future<void> recordLog({
    required String action,
    required String actorUid,
    required String actorName,
    required String departmentId,
    required String targetType,
    required String targetId,
    required String summary,
    String outcome = 'SUCCESS',
    String scope = '',
  }) async {
    try {
      final uid = auth.currentUser?.uid;
      if (uid == null || uid.isEmpty) {
        throw StateError('User must be signed in before writing audit logs.');
      }
      if (uid != actorUid) {
        throw StateError('Actor UID mismatch while writing audit log.');
      }
      await db.collection('audit_logs').doc().set({
        'action': _trunc(action, 60),
        'actorUid': uid,
        'actorName': _trunc(actorName, 100),
        'departmentId': departmentId.trim().isEmpty ? 'SYSTEM' : departmentId,
        'targetType': _trunc(targetType, 40),
        'targetId': _trunc(targetId, 128),
        'summary': _trunc(summary, 400),
        'outcome': _trunc(outcome, 40),
        'scope': _trunc(scope, 160),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      handleFirestoreError(e, OperationType.create, 'audit_logs', auth: auth);
      rethrow;
    }
  }
}
