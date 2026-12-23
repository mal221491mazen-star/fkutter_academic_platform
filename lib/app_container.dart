import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'core/audit/audit_model.dart';
import 'core/catalog/catalog_model.dart';
import 'core/config/academic_functions_client.dart';
import 'core/config/firebase_bootstrap.dart';
import 'core/identity/user_profile_model.dart';
import 'core/notifications/fcm_token_model.dart';
import 'core/roster/roster_model.dart';
import 'core/storage/cloud_storage_model.dart';

/// Dependency injection container mirroring Kotlin `AppContainer.kt`.
/// Feature models will be added here in Phases 2–6.
class AppContainer {
  AppContainer({required this.bootstrap});

  final FirebaseBootstrapResult bootstrap;

  /// CRITICAL: Always targets the named Firestore database ID.
  late final FirebaseFirestore firestore = bootstrap.firestore;

  late final FirebaseStorage firebaseStorage = FirebaseStorage.instance;

  late final CloudStorageModel cloudStorageModel =
      FirebaseCloudStorageModel(storage: firebaseStorage);

  late final AcademicFunctionsClient academicFunctionsClient =
      FirebaseAcademicFunctionsClient();

  late final AuditModel auditModel = FirestoreAuditModel(db: firestore);

  late final CatalogModel catalogModel = FirestoreCatalogModel(db: firestore);

  late final UserProfileModel userProfileModel = FirestoreUserProfileModel(
    db: firestore,
    functionsClient: academicFunctionsClient,
  );

  late final RosterModel rosterModel = FirestoreRosterModel(
    db: firestore,
    functionsClient: academicFunctionsClient,
  );

  late final FcmTokenModel fcmTokenModel =
      FirestoreFcmTokenModel(db: firestore);
}
