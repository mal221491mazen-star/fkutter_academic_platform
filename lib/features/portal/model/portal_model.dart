import '../../../core/catalog/catalog_model.dart';
import '../../../core/identity/user_profile_model.dart';
import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/user_profile.dart';

abstract interface class PortalModel {
  Stream<UserProfile?> observeUserProfile(String uid);
  Stream<List<College>> observeColleges();
  Stream<List<Department>> observeDepartments();
  Stream<List<Major>> observeMajors();
  Stream<List<StudyGroup>> observeStudyGroups();
}

class DefaultPortalModel implements PortalModel {
  DefaultPortalModel({
    required this.userProfileModel,
    required this.catalogModel,
  });

  final UserProfileModel userProfileModel;
  final CatalogModel catalogModel;

  @override
  Stream<UserProfile?> observeUserProfile(String uid) =>
      userProfileModel.observeUserProfile(uid);

  @override
  Stream<List<College>> observeColleges() =>
      catalogModel.observeColleges(includeInactive: false);

  @override
  Stream<List<Department>> observeDepartments() =>
      catalogModel.observeDepartments(includeInactive: false);

  @override
  Stream<List<Major>> observeMajors() =>
      catalogModel.observeMajors(includeInactive: false);

  @override
  Stream<List<StudyGroup>> observeStudyGroups() =>
      catalogModel.observeStudyGroups(includeInactive: false);
}
