import 'package:flutter/foundation.dart';

import '../../../core/mvc/base_controller.dart';
import '../model/auth_model.dart';

@immutable
class AuthUiState {
  const AuthUiState({
    this.isLoading = false,
    this.errorMessage,
    this.autoSignInAttempted = false,
  });

  final bool isLoading;
  final String? errorMessage;
  final bool autoSignInAttempted;

  AuthUiState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    bool? autoSignInAttempted,
  }) =>
      AuthUiState(
        isLoading: isLoading ?? this.isLoading,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        autoSignInAttempted: autoSignInAttempted ?? this.autoSignInAttempted,
      );
}

class AuthController extends BaseController {
  AuthController({required this.authModel});

  final AuthModel authModel;

  AuthUiState _state = const AuthUiState();
  AuthUiState get state => _state;

  Future<void> attemptAutoSignIn() async {
    if (_state.autoSignInAttempted || authModel.currentSession() != null) {
      return;
    }
    _state = _state.copyWith(autoSignInAttempted: true);
    try {
      await authModel.attemptLightweightGoogleSignIn();
    } catch (_) {
      // Silent fallback: keep interactive Google Sign-In button ready.
    }
  }

  Future<void> onGoogleSignInClicked() async {
    _state = _state.copyWith(isLoading: true, clearError: true);
    safeNotifyListeners();
    try {
      final session = await authModel.interactiveGoogleSignIn();
      if (session == null) {
        _state = _state.copyWith(isLoading: false);
        safeNotifyListeners();
      } else {
        _state = _state.copyWith(isLoading: false, clearError: true);
        safeNotifyListeners();
      }
    } catch (e) {
      debugPrint('AuthController: Google Sign-In failed: $e');
      _state = _state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Bad state: ', ''),
      );
      safeNotifyListeners();
    }
  }

  void dismissError() {
    _state = _state.copyWith(clearError: true);
    safeNotifyListeners();
  }
}
