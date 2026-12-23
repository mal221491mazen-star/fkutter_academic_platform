import 'package:flutter/foundation.dart';

/// Sealed UI state union mirroring Kotlin `core/mvc/UiState.kt`.
@immutable
sealed class UiState<T> {
  const UiState();
}

@immutable
final class UiLoading<T> extends UiState<T> {
  const UiLoading();
}

@immutable
final class UiSuccess<T> extends UiState<T> {
  const UiSuccess(this.data);

  final T data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UiSuccess<T> && other.data == data;

  @override
  int get hashCode => data.hashCode;
}

@immutable
final class UiError<T> extends UiState<T> {
  const UiError(this.message);

  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UiError<T> && other.message == message;

  @override
  int get hashCode => message.hashCode;
}
