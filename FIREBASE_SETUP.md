# Firebase Setup for `flutter_academic_platform`

The Kotlin Android app and this Flutter app share the **same Firebase backend**:

- **Project ID:** `gen-lang-client-0723638232`
- **Named Firestore Database ID:** `ai-studio-android-d8c37d98-7d49-42e6-9607-3386cb1858fd`
- **Cloud Functions Region:** `us-central1`

No changes are required to `firestore.rules`, `storage.rules`, `firestore.indexes.json`, or `functions/index.js`.

## Steps to Connect This Flutter App

1. **Decide the Android `applicationId`** in `android/app/build.gradle.kts`:
   - Option A (in-place replacement): change `applicationId` to `com.aistudio.academicdept.kqvtrm`.
   - Option B (parallel app): keep `com.example.flutter_academic_platform` and register it as a second Android app in Firebase Console.

2. **Add SHA-1 / SHA-256 fingerprints** in Firebase Console (required for Google Sign-In & App Check):
   ```powershell
   cd android
   .\gradlew signingReport
   ```

3. **Generate `firebase_options.dart` and download `google-services.json`**:
   ```powershell
   dart pub global activate flutterfire_cli
   flutterfire configure --project=gen-lang-client-0723638232
   ```
   Or manually download `google-services.json` from Firebase Console into `android/app/google-services.json` and apply the `com.google.gms.google-services` Gradle plugin.

4. **Update `FirebaseBootstrap.initialize()`** to pass `options: DefaultFirebaseOptions.currentPlatform` once `lib/firebase_options.dart` is generated.

5. **Always target the named Firestore database:**
   ```dart
   FirebaseFirestore.instanceFor(
     app: Firebase.app(),
     databaseId: FirebaseConstants.firestoreDatabaseId,
   )
   ```
