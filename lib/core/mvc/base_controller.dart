import 'package:flutter/foundation.dart';

/// Base MVC Controller mirroring Kotlin `core/mvc/MvcController.kt`.
abstract class BaseController extends ChangeNotifier {
  bool _disposed = false;

  bool get isDisposed => _disposed;

  @protected
  void safeNotifyListeners() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
