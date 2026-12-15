import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/training_progress.dart';

part 'training_state.freezed.dart';

/// Error kinds the training UI can act on; messages are localized in the
/// screens, never inside the state.
enum TrainingError {
  progressLoad,
  progressUnavailable,
  duplicateAction,
  questionDeleted,
  answerSave,
}

/// Immutable display state of the training progress.
///
/// [progress] mirrors the shared repository snapshot: it only changes
/// after the corresponding write persisted. [loading] is only `true` until
/// the first load completes, [saving] while an answer record is in flight,
/// and [error] carries the last failed operation kind.
@freezed
abstract class TrainingState with _$TrainingState {
  const factory TrainingState({
    @Default(TrainingProgress.empty) TrainingProgress progress,
    @Default(true) bool loading,
    @Default(false) bool saving,
    TrainingError? error,
  }) = _TrainingState;
}
