import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../../../core/mvc/ui_state.dart';
import '../model/regulation_document.dart';
import '../model/regulations_model.dart';

class RegulationsController extends BaseController {
  RegulationsController({
    required UserProfile initialProfile,
    required this.regulationsModel,
    required this.onFeedback,
  }) : _profile = initialProfile {
    _resubscribe();
  }

  final RegulationsModel regulationsModel;
  final void Function(String message) onFeedback;

  UserProfile _profile;
  StreamSubscription<List<RegulationDocument>>? _sub;

  UiState<List<RegulationDocument>> _regulationsState =
      const UiLoading<List<RegulationDocument>>();
  UiState<List<RegulationDocument>> get regulationsState => _regulationsState;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  UploadProgressState _uploadProgress = const UploadProgressState();
  UploadProgressState get uploadProgress => _uploadProgress;

  void updateProfile(UserProfile profile) {
    final changed = profile.uid != _profile.uid ||
        profile.role != _profile.role ||
        profile.departmentId != _profile.departmentId;
    _profile = profile;
    if (changed) _resubscribe();
  }

  void _resubscribe() {
    _sub?.cancel();
    final Stream<List<RegulationDocument>> stream;
    if (_profile.isSystemAdmin) {
      stream = regulationsModel.observeAllRegulations();
    } else if (_profile.isDepartmentHead ||
        _profile.isDean ||
        _profile.isFacultyMember) {
      stream = regulationsModel.observeRegulationsForDepartmentHead(
        _profile.assignedDepartmentIds,
      );
    } else {
      stream = regulationsModel.observeRegulationsForStudent(
        _profile.departmentId,
      );
    }

    _sub = stream.listen(
      (list) {
        _regulationsState = UiSuccess<List<RegulationDocument>>(list);
        safeNotifyListeners();
      },
      onError: (Object error) {
        debugPrint('RegulationsController error: $error');
        _regulationsState = const UiError<List<RegulationDocument>>(
          'تعذر تحميل اللوائح الأكاديمية.',
        );
        safeNotifyListeners();
      },
    );
  }

  Future<void> saveRegulation({
    String? existingId,
    required String title,
    required String description,
    required String documentCode,
    required RegulationScope scope,
    required String collegeId,
    required String departmentId,
    required AcademicYear academicLevel,
    required String versionLabel,
    required String fileName,
    required int fileSizeBytes,
    required String pdfUrl,
    required String articleHighlights,
    required VoidCallback onSaved,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await regulationsModel.saveRegulationWithPolicy(
        actor: _profile,
        existingId: existingId,
        title: title,
        description: description,
        documentCode: documentCode,
        scope: scope,
        collegeId: collegeId,
        departmentId: departmentId,
        academicLevel: academicLevel,
        versionLabel: versionLabel,
        fileName: fileName,
        fileSizeBytes: fileSizeBytes,
        pdfUrl: pdfUrl,
        articleHighlights: articleHighlights,
        onUploadProgress: (p) {
          _uploadProgress = p;
          safeNotifyListeners();
        },
      );
      onFeedback(
        existingId == null ? 'تم نشر اللائحة بنجاح' : 'تم تحديث اللائحة',
      );
      onSaved();
    } catch (e) {
      final msg = e is ArgumentError
          ? (e.message?.toString() ?? 'تعذر حفظ اللائحة')
          : e.toString().replaceFirst('Bad state: ', '');
      onFeedback(msg);
    } finally {
      _uploadProgress = const UploadProgressState();
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> deleteRegulation(RegulationDocument doc) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await regulationsModel.deleteRegulation(actor: _profile, regulation: doc);
      onFeedback('تم حذف اللائحة');
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> recordOpened(RegulationDocument doc, String actionType) {
    return regulationsModel.recordRegulationOpened(
      actor: _profile,
      regulation: doc,
      actionType: actionType,
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
