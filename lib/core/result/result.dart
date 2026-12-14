/// A typed result contract for operations that can fail in expected,
/// recoverable ways.
///
/// `Result<T>` makes failure explicit at the type level so use cases and
/// repositories never signal expected failures with exceptions. Unexpected
/// programming errors still throw.
///
/// Expected failures are always described by an [AppFailure] subclass; the
/// mapping to user-visible, localized messages happens in the Presentation
/// layer.
library;

import '../errors/app_failure.dart';

/// The immutable outcome of an operation, either [Success] or [Failure].
sealed class Result<T> {
  const Result();

  const factory Result.success(T value) = Success<T>;

  const factory Result.failure(AppFailure failure) = Failure<T>;

  /// A success result for an operation that completes without producing
  /// a value.
  static Result<void> voidSuccess() => const Success<void>(null);

  bool get isSuccess => this is Success<T>;

  bool get isFailure => this is Failure<T>;

  /// The value of a successful result, otherwise `null`.
  T? get valueOrNull => switch (this) {
    final Success<T> success => success.value,
    _ => null,
  };

  /// The failure of a failed result, otherwise `null`.
  AppFailure? get failureOrNull => switch (this) {
    final Failure<T> failure => failure.failure,
    _ => null,
  };

  /// Applies one of the given functions depending on the variant.
  R fold<R>(
    R Function(T value) onSuccess,
    R Function(AppFailure failure) onFailure,
  ) => switch (this) {
    final Success<T> success => onSuccess(success.value),
    final Failure<T> failure => onFailure(failure.failure),
  };

  /// Applies one of the given functions depending on the variant.
  R when<R>({
    required R Function(T value) success,
    required R Function(AppFailure failure) failure,
  }) => fold(success, failure);
}

/// A result carrying the produced value.
final class Success<T> extends Result<T> {
  const Success(this.value);

  final T value;

  @override
  String toString() => 'Success($value)';
}

/// A result carrying a typed, sanitized failure description.
final class Failure<T> extends Result<T> {
  const Failure(this.failure);

  final AppFailure failure;

  @override
  String toString() => 'Failure($failure)';
}
