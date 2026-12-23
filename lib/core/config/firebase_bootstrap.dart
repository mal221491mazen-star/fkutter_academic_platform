import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'app_check_config.dart';
import 'firebase_constants.dart';

/// Result of attempting to bootstrap Firebase during app startup.
@immutable
class FirebaseBootstrapResult {
  const FirebaseBootstrapResult({
    required this.isInitialized,
    required this.databaseId,
    this.errorMessage,
  });

  final bool isInitialized;
  final String databaseId;
  final String? errorMessage;

  /// Returns a handle to the named Firestore database when Firebase is ready.
  /// Always uses [FirebaseConstants.firestoreDatabaseId] rather than default.
  FirebaseFirestore get firestore {
    if (!isInitialized) {
      throw StateError(
        'Firebase is not initialized yet. Complete FIREBASE_SETUP.md steps first.',
      );
    }
    return FirebaseFirestore.instanceFor(
      app: Firebase.app(),
      databaseId: databaseId,
    );
  }
}

/// Initializes Firebase Core and App Check safely.
///
/// Until `google-services.json` / `firebase_options.dart` are added via
/// `flutterfire configure`, this captures the error gracefully so the Flutter
/// app can still compile and launch into the Phase 0 setup shell.
abstract final class FirebaseBootstrap {
  static Future<FirebaseBootstrapResult> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      await configureAppCheck();
      return const FirebaseBootstrapResult(
        isInitialized: true,
        databaseId: FirebaseConstants.firestoreDatabaseId,
      );
    } catch (e) {
      debugPrint('FirebaseBootstrap: Initialization pending setup — $e');
      return FirebaseBootstrapResult(
        isInitialized: false,
        databaseId: FirebaseConstants.firestoreDatabaseId,
        errorMessage: e.toString(),
      );
    }
  }
}
