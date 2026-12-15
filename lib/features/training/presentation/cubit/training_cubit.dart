import 'dart:async';

import 'package:bloc/bloc.dart';

import '../../../../core/result/result.dart';
import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../domain/entities/progress_failure.dart';
import '../../domain/entities/training_progress.dart';
import '../../domain/repositories/progress_repository.dart';
import 'training_state.dart';

/// Application-scoped observer of the shared progress repository.
///
/// The repository owns the durable snapshot and emits updates only after
/// successful persistence. This Cubit exposes typed operation results to its
/// callers and never becomes a second progress store.
class TrainingCubit extends Cubit<TrainingState> {
  TrainingCubit(this._repository)
    : super(TrainingState(progress: _repository.progress)) {
    _subscription = _repository.updates.listen(
      (progress) => emit(state.copyWith(progress: progress)),
    );
  }

  final ProgressRepository _repository;
  StreamSubscription<TrainingProgress>? _subscription;

  /// Guards duplicate answer submissions: they fail explicitly instead of
  /// being queued as another answer action.
  bool _recording = false;

  /// Shared repository retained for legacy composition/test adapters; new
  /// consumers should receive the narrow Domain capability they need.
  ProgressRepository get repository => _repository;

  /// Reads persisted scores, dropping entries for questions no longer in the
  /// catalog. A failed read preserves the current snapshot and reports a
  /// failed result.
  Future<Result<void>> load() async {
    final result = await _repository.load();
    if (result case Success<void>()) {
      emit(
        state.copyWith(
          progress: _repository.progress,
          loading: false,
          error: null,
        ),
      );
    } else {
      emit(state.copyWith(loading: false, error: TrainingError.progressLoad));
    }
    return result;
  }

  /// Legacy presentation wrapper for answer recording.
  ///
  /// New production callers should use the narrow Domain
  /// [QuestionAnswerRecorder] contract directly. Concurrent requests return
  /// [ProgressFailure.duplicateAction]; all failures remain typed.
  @Deprecated('Use QuestionAnswerRecorder.recordAnswer instead.')
  Future<Result<void>> record(
    InterviewQuestion question, {
    required bool knewAnswer,
  }) async {
    if (_recording) {
      const failure = ProgressFailure.duplicateAction();
      emit(state.copyWith(error: TrainingError.duplicateAction));
      return const Result.failure(failure);
    }
    _recording = true;
    emit(state.copyWith(saving: true, error: null));
    try {
      final result = await _repository.recordAnswer(
        question,
        knewAnswer: knewAnswer,
      );
      emit(
        state.copyWith(
          saving: false,
          error: switch (result.failureOrNull) {
            ProgressFailure(reason: ProgressFailureReason.duplicateAction) =>
              TrainingError.duplicateAction,
            ProgressFailure(reason: ProgressFailureReason.questionDeleted) =>
              TrainingError.questionDeleted,
            ProgressFailure(reason: ProgressFailureReason.unavailable) =>
              TrainingError.progressUnavailable,
            null => null,
            _ => TrainingError.answerSave,
          },
        ),
      );
      return result;
    } finally {
      _recording = false;
    }
  }

  Future<Result<void>> resetTopicProgress(InterviewTopic topic) async {
    final result = await _repository.resetTopicProgress(topic);
    if (result.isSuccess) emit(state.copyWith(error: null));
    return result;
  }

  Future<Result<void>> resetProgress() async {
    final result = await _repository.resetProgress();
    if (result.isSuccess) emit(state.copyWith(error: null));
    return result;
  }

  Future<Result<void>> restoreProgress(
    Map<String, int> scores, {
    bool merge = false,
  }) async {
    final result = await _repository.restoreProgress(scores, merge: merge);
    if (result.isSuccess) emit(state.copyWith(error: null));
    return result;
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    return super.close();
  }
}
