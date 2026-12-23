import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/model/batch_commit_models.dart';

abstract interface class AuthModel {
  Stream<AuthUserSession?> observeAuthSession();
  AuthUserSession? currentSession();
  Future<AuthUserSession> signInWithGoogleIdToken(String idToken);
  Future<AuthUserSession?> attemptLightweightGoogleSignIn();
  Future<AuthUserSession?> interactiveGoogleSignIn();
  Future<void> signOut();
}

/// Firebase Auth + Google Sign-In v7 implementation mirroring Kotlin `AuthModel.kt`.
class FirebaseAuthModel implements AuthModel {
  FirebaseAuthModel({
    FirebaseAuth? auth,
    GoogleSignIn? googleSignIn,
    this.serverClientId,
  })  : auth = auth ?? FirebaseAuth.instance,
        googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  final FirebaseAuth auth;
  final GoogleSignIn googleSignIn;
  final String? serverClientId;

  bool _googleInitialized = false;

  Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    await googleSignIn.initialize(
      serverClientId: (serverClientId != null && serverClientId!.trim().isNotEmpty)
          ? serverClientId!.trim()
          : null,
    );
    _googleInitialized = true;
  }

  AuthUserSession _toSession(User user) {
    final name = user.displayName?.trim();
    return AuthUserSession(
      uid: user.uid,
      displayName: (name != null && name.isNotEmpty) ? name : 'مستخدم أكاديمي',
      email: user.email ?? '',
    );
  }

  @override
  Stream<AuthUserSession?> observeAuthSession() {
    return auth.authStateChanges().map(
          (user) => user == null ? null : _toSession(user),
        );
  }

  @override
  AuthUserSession? currentSession() {
    final user = auth.currentUser;
    return user == null ? null : _toSession(user);
  }

  @override
  Future<AuthUserSession> signInWithGoogleIdToken(String idToken) async {
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final result = await auth.signInWithCredential(credential);
    final user = result.user;
    if (user == null) {
      throw StateError('لم يتم العثور على بيانات المستخدم بعد المصادقة.');
    }
    return _toSession(user);
  }

  @override
  Future<AuthUserSession?> attemptLightweightGoogleSignIn() async {
    await _ensureGoogleInitialized();
    final future = googleSignIn.attemptLightweightAuthentication();
    if (future == null) return null;
    final account = await future;
    final idToken = account?.authentication.idToken;
    if (idToken == null || idToken.trim().isEmpty) return null;
    return signInWithGoogleIdToken(idToken);
  }

  @override
  Future<AuthUserSession?> interactiveGoogleSignIn() async {
    await _ensureGoogleInitialized();
    try {
      final account = await googleSignIn.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.trim().isEmpty) {
        throw StateError('تعذر الحصول على رمز مصادقة Google (idToken).');
      }
      return await signInWithGoogleIdToken(idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureGoogleInitialized();
      await googleSignIn.signOut();
    } catch (e) {
      debugPrint('Auth: Failed to sign out Google session: $e');
    } finally {
      await auth.signOut();
    }
  }
}
