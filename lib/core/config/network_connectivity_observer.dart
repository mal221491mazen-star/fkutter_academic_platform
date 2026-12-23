import 'package:connectivity_plus/connectivity_plus.dart';

/// Observes device network availability reactively.
/// Ported from Kotlin `core/config/NetworkConnectivityObserver.kt`.
abstract final class NetworkConnectivityObserver {
  static bool _isOnline(List<ConnectivityResult> results) {
    if (results.isEmpty) return false;
    return results.any((r) => r != ConnectivityResult.none);
  }

  static Stream<bool> observeIsOnline([Connectivity? connectivity]) async* {
    final instance = connectivity ?? Connectivity();
    try {
      final initial = await instance.checkConnectivity();
      yield _isOnline(initial);
    } catch (_) {
      yield true;
    }
    yield* instance.onConnectivityChanged.map(_isOnline).distinct();
  }
}
