import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

enum OperationType {
  create('create'),
  update('update'),
  delete('delete'),
  list('list'),
  get('get'),
  write('write');

  const OperationType(this.value);

  final String value;
}

/// Logs structured Firestore error diagnostics matching Kotlin `FirestoreErrorHandler.kt`.
String handleFirestoreError(
  Object error,
  OperationType operationType,
  String? path, {
  FirebaseAuth? auth,
}) {
  User? currentUser;
  try {
    currentUser = (auth ?? FirebaseAuth.instance).currentUser;
  } catch (_) {
    currentUser = null;
  }

  final payload = <String, dynamic>{
    'error': error.toString(),
    'operationType': operationType.value,
    'path': path,
    'authInfo': {
      'userId': currentUser?.uid,
      'email': currentUser?.email,
      'emailVerified': currentUser?.emailVerified,
      'tenantId': currentUser?.tenantId,
      'providerInfo': currentUser?.providerData
              .map(
                (p) => {
                  'providerId': p.providerId,
                  'email': p.email,
                },
              )
              .toList() ??
          const [],
    },
  };

  final jsonString = jsonEncode(payload);
  debugPrint('FirestoreError: $jsonString');
  return jsonString;
}
