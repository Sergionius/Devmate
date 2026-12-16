import '../../../../core/errors/app_failure.dart';

/// Expected reasons a progress answer cannot be recorded.
enum ProgressFailureReason {
  /// Another answer submission is already being persisted.
  duplicateAction,

  /// The question was removed from the current catalog.
  questionDeleted,

  /// Progress has not loaded successfully yet.
  unavailable,
}

/// A typed progress operation failure.
final class ProgressFailure extends AppFailure {
  const ProgressFailure.duplicateAction()
    : reason = ProgressFailureReason.duplicateAction,
      super(AppFailureCode.validation);

  const ProgressFailure.questionDeleted()
    : reason = ProgressFailureReason.questionDeleted,
      super(AppFailureCode.validation);

  const ProgressFailure.unavailable()
    : reason = ProgressFailureReason.unavailable,
      super(AppFailureCode.storageUnavailable);

  final ProgressFailureReason reason;
}
