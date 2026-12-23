import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../../../core/mvc/ui_state.dart';
import '../model/announcements_model.dart';

class AnnouncementsController extends BaseController {
  AnnouncementsController({
    required UserProfile initialProfile,
    required String initialDeptId,
    required this.announcementsModel,
    required this.onFeedback,
  })  : _profile = initialProfile,
        _selectedDeptId = initialDeptId {
    _resubscribe();
  }

  final AnnouncementsModel announcementsModel;
  final void Function(String message) onFeedback;

  UserProfile _profile;
  String _selectedDeptId;

  StreamSubscription<List<AcademicPost>>? _postsSub;
  StreamSubscription<List<AcademicPost>>? _announcementsSub;

  UiState<List<AcademicPost>> _postsState = const UiLoading<List<AcademicPost>>();
  UiState<List<AcademicPost>> get postsState => _postsState;

  UiState<List<AcademicPost>> _announcementsState =
      const UiLoading<List<AcademicPost>>();
  UiState<List<AcademicPost>> get announcementsState => _announcementsState;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  UploadProgressState _uploadProgress = const UploadProgressState();
  UploadProgressState get uploadProgress => _uploadProgress;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  AnnouncementType? _selectedTypeFilter;
  AnnouncementType? get selectedTypeFilter => _selectedTypeFilter;

  void updateScope(UserProfile profile, String selectedDeptId) {
    final changed = profile.uid != _profile.uid ||
        profile.role != _profile.role ||
        profile.departmentId != _profile.departmentId ||
        profile.majorId != _profile.majorId ||
        profile.groupId != _profile.groupId ||
        profile.academicYear != _profile.academicYear ||
        selectedDeptId != _selectedDeptId;
    _profile = profile;
    _selectedDeptId = selectedDeptId;
    if (changed) _resubscribe();
  }

  String _resolveStaffDeptId() {
    if (_profile.assignedDepartmentIds.contains(_selectedDeptId)) {
      return _selectedDeptId;
    }
    return _profile.assignedDepartmentIds.isNotEmpty
        ? _profile.assignedDepartmentIds.first
        : '';
  }

  void _resubscribe() {
    _postsSub?.cancel();
    _announcementsSub?.cancel();

    final Stream<List<AcademicPost>> postsStream;
    if (_profile.isSystemAdmin) {
      postsStream = announcementsModel.observeAllPosts();
    } else if (_profile.isDepartmentHead ||
        _profile.isDean ||
        _profile.isFacultyMember) {
      final dept = _resolveStaffDeptId();
      postsStream = dept.isEmpty
          ? Stream.value(const [])
          : announcementsModel.observeDepartmentPosts(dept);
    } else {
      postsStream = announcementsModel.observePublishedPostsForStudent(_profile);
    }

    _postsSub = postsStream.listen(
      (list) {
        _postsState = UiSuccess<List<AcademicPost>>(list);
        safeNotifyListeners();
      },
      onError: (Object error) {
        debugPrint('AnnouncementsController posts error: $error');
        _postsState = const UiError<List<AcademicPost>>('تعذر تحميل المنشورات.');
        safeNotifyListeners();
      },
    );

    _announcementsSub = announcementsModel
        .observeRecentAnnouncements(
          _profile,
          managementDeptId: _selectedDeptId,
        )
        .listen(
      (list) {
        _announcementsState = UiSuccess<List<AcademicPost>>(list);
        safeNotifyListeners();
      },
      onError: (Object error) {
        debugPrint('AnnouncementsController announcements error: $error');
        _announcementsState = const UiError<List<AcademicPost>>(
          'تعذر تحميل إعلانات القسم.',
        );
        safeNotifyListeners();
      },
    );
  }

  void updateSearchQuery(String query) {
    _searchQuery = query;
    safeNotifyListeners();
  }

  void selectTypeFilter(AnnouncementType? type) {
    _selectedTypeFilter = type;
    safeNotifyListeners();
  }

  Future<void> savePost({
    AcademicPost? existingPost,
    required String title,
    required String content,
    required PostCategory category,
    required PostStatus status,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    int? dueAtMillis,
    String? courseName,
    String? taskInstructions,
    required List<PostAttachment> attachments,
    required bool notifyAudience,
    bool pinned = false,
    AnnouncementType announcementType = AnnouncementType.generalNews,
    AcademicPostScope scope = AcademicPostScope.department,
    String courseCode = '',
    bool isSharedCourse = false,
    required void Function(String postId) onSaved,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      final postId = await announcementsModel.savePostWithPolicy(
        actor: _profile,
        existingPost: existingPost,
        title: title,
        content: content,
        category: category,
        status: status,
        collegeId: collegeId,
        departmentId: departmentId,
        majorId: majorId,
        groupId: groupId,
        academicYear: academicYear,
        dueAtMillis: dueAtMillis,
        courseName: courseName,
        taskInstructions: taskInstructions,
        attachments: attachments,
        notifyAudience: notifyAudience,
        pinned: pinned,
        announcementType: announcementType,
        scope: scope,
        courseCode: courseCode,
        isSharedCourse: isSharedCourse,
        onUploadProgress: (progress) {
          _uploadProgress = progress;
          safeNotifyListeners();
        },
      );
      onFeedback(
        switch (status) {
          PostStatus.published => notifyAudience
              ? 'تم نشر المنشور وإرسال التنبيه للجمهور المستهدف'
              : 'تم نشر المنشور بنجاح',
          PostStatus.draft => 'تم حفظ المسودة',
          _ => 'تم تحديث المنشور',
        },
      );
      onSaved(postId);
    } catch (e) {
      final msg = e is ArgumentError
          ? (e.message?.toString() ?? 'تعذر حفظ المنشور')
          : e.toString().replaceFirst('Bad state: ', '');
      onFeedback(msg);
    } finally {
      _uploadProgress = const UploadProgressState();
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> toggleAnnouncementPinned(AcademicPost post, bool pinned) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await announcementsModel.toggleAnnouncementPin(
        actor: _profile,
        post: post,
        pinned: pinned,
      );
      onFeedback(
        pinned ? 'تم تثبيت الإعلان أعلى اللوحة' : 'تم إلغاء تثبيت الإعلان',
      );
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> changePostStatus(
    AcademicPost post,
    PostStatus newStatus, {
    bool sendNotification = false,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await announcementsModel.changePostStatus(
        actor: _profile,
        post: post,
        newStatus: newStatus,
        sendNotificationOnPublish: sendNotification,
      );
      onFeedback('تم تحديث حالة المنشور إلى ${newStatus.arabicLabel}');
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<AcademicPost?> getPostById(String postId) async {
    try {
      return await announcementsModel.getPostById(postId);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _postsSub?.cancel();
    _announcementsSub?.cancel();
    super.dispose();
  }
}
