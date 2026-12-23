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
import 'features/announcements/model/announcements_model.dart';
import 'features/auth/model/auth_model.dart';
import 'features/governance/model/governance_model.dart';
import 'features/notifications/model/notifications_model.dart';
import 'features/onboarding/model/onboarding_model.dart';
import 'features/portal/model/portal_model.dart';
import 'features/profile/model/profile_model.dart';
import 'features/regulations/model/regulations_model.dart';
import 'features/schedule/model/schedule_model.dart';
import 'features/tasks/model/tasks_model.dart';
import 'firebase_options.dart';

/// Dependency injection container mirroring Kotlin `AppContainer.kt`.
class AppContainer {
  AppContainer({
    required this.bootstrap,
    this.authModelOverride,
    this.userProfileModelOverride,
    this.catalogModelOverride,
    this.rosterModelOverride,
    this.auditModelOverride,
    this.notificationsModelOverride,
    this.announcementsModelOverride,
    this.profileModelOverride,
    this.tasksModelOverride,
    this.regulationsModelOverride,
    this.scheduleModelOverride,
    this.governanceModelOverride,
    this.cloudStorageModelOverride,
  });

  final FirebaseBootstrapResult bootstrap;
  final AuthModel? authModelOverride;
  final UserProfileModel? userProfileModelOverride;
  final CatalogModel? catalogModelOverride;
  final RosterModel? rosterModelOverride;
  final AuditModel? auditModelOverride;
  final NotificationsModel? notificationsModelOverride;
  final AnnouncementsModel? announcementsModelOverride;
  final ProfileModel? profileModelOverride;
  final TasksModel? tasksModelOverride;
  final RegulationsModel? regulationsModelOverride;
  final ScheduleModel? scheduleModelOverride;
  final GovernanceModel? governanceModelOverride;
  final CloudStorageModel? cloudStorageModelOverride;

  /// CRITICAL: Always targets the named Firestore database ID.
  late final FirebaseFirestore firestore = bootstrap.firestore;

  late final FirebaseStorage firebaseStorage = FirebaseStorage.instance;

  late final CloudStorageModel cloudStorageModel =
      cloudStorageModelOverride ??
          FirebaseCloudStorageModel(storage: firebaseStorage);

  late final AcademicFunctionsClient academicFunctionsClient =
      FirebaseAcademicFunctionsClient();

  late final AuditModel auditModel =
      auditModelOverride ?? FirestoreAuditModel(db: firestore);

  late final CatalogModel catalogModel =
      catalogModelOverride ?? FirestoreCatalogModel(db: firestore);

  late final UserProfileModel userProfileModel = userProfileModelOverride ??
      FirestoreUserProfileModel(
        db: firestore,
        functionsClient: academicFunctionsClient,
      );

  late final RosterModel rosterModel = rosterModelOverride ??
      FirestoreRosterModel(
        db: firestore,
        functionsClient: academicFunctionsClient,
      );

  late final AuthModel authModel = authModelOverride ??
      FirebaseAuthModel(
        serverClientId: DefaultFirebaseOptions.googleServerClientId,
      );

  late final FcmTokenModel fcmTokenModel =
      FirestoreFcmTokenModel(db: firestore);

  late final NotificationsModel notificationsModel =
      notificationsModelOverride ?? FirestoreNotificationsModel(db: firestore);

  late final AnnouncementsModel announcementsModel =
      announcementsModelOverride ??
          FirestoreAnnouncementsModel(
            db: firestore,
            auditModel: auditModel,
            notificationDispatcher: notificationsModel,
            cloudStorageModel: cloudStorageModel,
          );

  late final ProfileModel profileModel = profileModelOverride ??
      FirestoreProfileModel(
        authModel: authModel,
        userProfileModel: userProfileModel,
        rosterModel: rosterModel,
        auditModel: auditModel,
        fcmTokenModel: fcmTokenModel,
      );

  late final TasksModel tasksModel = tasksModelOverride ??
      FirestoreTasksModel(
        db: firestore,
        auditModel: auditModel,
        notificationDispatcher: notificationsModel,
        cloudStorageModel: cloudStorageModel,
      );

  late final RegulationsModel regulationsModel = regulationsModelOverride ??
      FirestoreRegulationsModel(
        db: firestore,
        auditModel: auditModel,
        cloudStorageModel: cloudStorageModel,
      );

  late final ScheduleModel scheduleModel = scheduleModelOverride ??
      FirestoreScheduleModel(
        db: firestore,
        auditModel: auditModel,
        notificationDispatcher: notificationsModel,
        rosterModel: rosterModel,
        catalogModel: catalogModel,
        publishScheduleAnnouncement: (actor, post) =>
            announcementsModel.savePostWithPolicy(
          actor: actor,
          title: post.title,
          content: post.content,
          category: post.category,
          status: post.status,
          collegeId: post.collegeId,
          departmentId: post.departmentId,
          majorId: post.majorId,
          groupId: post.groupId,
          academicYear: post.academicYear,
          attachments: post.attachments,
          notifyAudience: post.notifyAudience,
          scope: post.scope,
        ),
      );

  late final GovernanceModel governanceModel = governanceModelOverride ??
      FirestoreGovernanceModel(
        userProfileModel: userProfileModel,
        catalogModel: catalogModel,
        rosterModel: rosterModel,
        auditModel: auditModel,
      );

  late final OnboardingModel onboardingModel = OnboardingModel(
    authModel: authModel,
    userProfileModel: userProfileModel,
    catalogModel: catalogModel,
    rosterModel: rosterModel,
  );

  late final PortalModel portalModel = DefaultPortalModel(
    userProfileModel: userProfileModel,
    catalogModel: catalogModel,
  );
}
