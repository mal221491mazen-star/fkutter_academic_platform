/// Single source of truth for Firebase and notification identifiers shared
/// with the existing Kotlin Android Academic Platform backend.
abstract final class FirebaseConstants {
  /// Firebase project ID from `.firebaserc`.
  static const String projectId = 'gen-lang-client-0723638232';

  /// CRITICAL: Always pass this named database ID to `FirebaseFirestore.instanceFor`.
  /// Never use parameterless `FirebaseFirestore.instance`.
  static const String firestoreDatabaseId =
      'ai-studio-android-d8c37d98-7d49-42e6-9607-3386cb1858fd';

  /// Default Cloud Functions deployment region (`functions/index.js`).
  static const String functionsRegion = 'us-central1';

  /// reCAPTCHA site key used for App Check in web/non-Play release builds.
  static const String recaptchaSiteKey =
      '6Lf-w0YuAAAAAC2L1ZHp6aDJ8FRN0Hitd4_c72d6';

  /// Optional `--dart-define=FIREBASE_APPCHECK_DEBUG_TOKEN=...` override.
  static const String appCheckDebugToken = String.fromEnvironment(
    'FIREBASE_APPCHECK_DEBUG_TOKEN',
  );

  /// Notification channel IDs matching `AndroidManifest.xml` & `functions/index.js`.
  static const String alertsChannelId = 'academic_department_alerts';
  static const String taskDeadlinesChannelId = 'academic_task_deadlines';
}
