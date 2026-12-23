import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fcm_payload_helper.dart';

abstract interface class FcmTokenModel {
  Future<void> syncCurrentDeviceToken({
    required String uid,
    required bool notificationsEnabled,
  });

  Future<void> registerToken({required String uid, required String token});

  Future<void> unregisterCurrentDeviceToken(String uid);
}

class FirestoreFcmTokenModel implements FcmTokenModel {
  FirestoreFcmTokenModel({
    required this.db,
    FirebaseAuth? auth,
    FirebaseMessaging? messaging,
  })  : auth = auth ?? FirebaseAuth.instance,
        _messagingProvider = messaging != null
            ? (() => messaging)
            : (() => FirebaseMessaging.instance);

  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final FirebaseMessaging Function() _messagingProvider;

  static String _enabledKey(String uid) => 'notifications_enabled_$uid';
  static String _lastTokenKey(String uid) => 'last_fcm_token_$uid';

  String get _platformName =>
      Platform.isIOS ? FcmPayloadHelper.platformIos : FcmPayloadHelper.platformAndroid;

  @override
  Future<void> syncCurrentDeviceToken({
    required String uid,
    required bool notificationsEnabled,
  }) async {
    if (uid.trim().isEmpty || auth.currentUser?.uid != uid) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey(uid), notificationsEnabled);

    if (notificationsEnabled) {
      try {
        // Phase 3 wires `onRegistered` stream listener; keep `getToken()` for on-demand sync.
        // ignore: deprecated_member_use
        final token = await _messagingProvider().getToken();
        if (token != null && token.trim().isNotEmpty) {
          await registerToken(uid: uid, token: token);
        }
      } catch (e) {
        debugPrint('FcmTokenModel: Unable to fetch FCM token: $e');
      }
    } else {
      await unregisterCurrentDeviceToken(uid);
    }
  }

  @override
  Future<void> registerToken({
    required String uid,
    required String token,
  }) async {
    if (uid.trim().isEmpty || auth.currentUser?.uid != uid) return;
    final cleanToken = token.trim();
    if (!FcmPayloadHelper.isValidToken(cleanToken)) {
      throw ArgumentError('Invalid FCM registration token');
    }
    final prefs = await SharedPreferences.getInstance();
    final previousToken = prefs.getString(_lastTokenKey(uid));

    final tokenCol = db.collection('users').doc(uid).collection('fcm_tokens');
    final docId = FcmPayloadHelper.tokenDocumentId(cleanToken);
    await tokenCol.doc(docId).set({
      'token': cleanToken,
      'platform': _platformName,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (previousToken != null &&
        previousToken.trim().isNotEmpty &&
        previousToken != cleanToken) {
      final oldDocId = FcmPayloadHelper.tokenDocumentId(previousToken);
      try {
        await tokenCol.doc(oldDocId).delete();
      } catch (_) {}
    }
    await prefs.setString(_lastTokenKey(uid), cleanToken);
  }

  @override
  Future<void> unregisterCurrentDeviceToken(String uid) async {
    if (uid.trim().isEmpty || auth.currentUser?.uid != uid) return;
    final prefs = await SharedPreferences.getInstance();
    var tokenToDelete = prefs.getString(_lastTokenKey(uid));
    if (tokenToDelete == null || !FcmPayloadHelper.isValidToken(tokenToDelete)) {
      try {
        // ignore: deprecated_member_use
        final current = await _messagingProvider().getToken();
        if (current != null && FcmPayloadHelper.isValidToken(current)) {
          tokenToDelete = current;
        }
      } catch (_) {}
    }
    if (tokenToDelete != null && tokenToDelete.trim().isNotEmpty) {
      final docId = FcmPayloadHelper.tokenDocumentId(tokenToDelete);
      try {
        await db
            .collection('users')
            .doc(uid)
            .collection('fcm_tokens')
            .doc(docId)
            .delete();
      } catch (e) {
        debugPrint('FcmTokenModel: Failed to delete FCM token: $e');
      }
    }
    await prefs.remove(_lastTokenKey(uid));
  }
}
