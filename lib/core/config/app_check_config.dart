import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// Configures Firebase App Check mirroring `core/config/AppCheckConfig.kt`.
Future<void> configureAppCheck() async {
  try {
    if (kDebugMode) {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: const AndroidDebugProvider(),
        providerApple: const AppleDebugProvider(),
      );
      debugPrint('AppCheckInit: Debug App Check provider activated.');
    } else {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: const AndroidPlayIntegrityProvider(),
        providerApple: const AppleDeviceCheckProvider(),
      );
      debugPrint('AppCheckInit: Release App Check provider activated.');
    }
  } catch (e, st) {
    debugPrint('AppCheckInit: Failed to activate Firebase App Check: $e\n$st');
  }
}
