import 'dart:async';

import 'package:bloc/bloc.dart';

import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../domain/entities/training_progress.dart';
import '../../domain/repositories/progress_repository.dart';
import 'training_state.dart';

/// Application-scoped container for the training progress.
///
/// Created once by the composition root for the whole app run; screens and
/// route builders must never dispose or recreate it. The cubit owns no
/// progress truth of its own: it starts aligned with the repository
/// snapshot, refreshes whenever the repository reports a persisted change,
/// and screens reach mutations through it so all consumers keep working on
/// the same instance. Storage failures surface as [TrainingError] state for
/// answers (the caller learns the outcome) and as rethrown errors for
/// resets and restoration (screens show the failure notices).
class TrainingCubit extends Cubit<TrainingState> {
  TrainingCubit(this._repository)
    : super(TrainingState(progress: _repository.progress)) {
    _subscription = _repository.updates.listen(
      (progress) => emit(state.copyWith(progress: progress)),
    );
  }

  final ProgressRepository _repository;
  StreamSubscription<TrainingProgress>? _subscription;

  /// Guards concurrent answer records: while one record is in flight the
  /// next one is rejected instead of queued, matching the previous
  /// ViewModel behavior.
  bool _recording = false;

  /// Progress storage behind this cubit; AI tools and backup consumers
  /// share the same instance so every change is observable through this
  /// cubit's state.
  ProgressRepository get repository => _repository;

  /// Reads the persisted scores into the state, dropping entries for
  /// questions that no longer exist in the catalog. A read failure keeps
  /// the current state and reports [TrainingError.progressLoad].
  Future<void> load() async {
    try {
      await _repository.load();
      emit(
        state.copyWith(
          progress: _repository.progress,
          loading: false,
          error: null,
        ),
      );
    } catch (_) {
      emit(state.copyWith(loading: false, error: TrainingError.progressLoad));
    }
  }

  /// Records an answer and returns whether it was saved. While another
  /// record is in flight the call is rejected with `false`; a failed
  /// record reports [TrainingError.answerSave] and never advances the
  /// visible progress.
  Future<bool> record(
    InterviewQuestion question, {
    required bool knewAnswer,
  }) async {
    if (_recording) return false;
    _recording = true;
    emit(state.copyWith(saving: true, error: null));
    try {
      final saved = await _repository.recordAnswer(
        question,
        knewAnswer: knewAnswer,
      );
      emit(
        state.copyWith(
          saving: false,
          error: saved ? null : TrainingError.answerSave,
        ),
      );
      return saved;
    } catch (_) {
      emit(state.copyWith(saving: false, error: TrainingError.answerSave));
      return false;
    } finally {
      _recording = false;
    }
  }

  /// Clears the scores of [topic]'s questions; rethrows storage failures.
  Future<void> resetTopicProgress(InterviewTopic topic) async {
    await _repository.resetTopicProgress(topic);
    emit(state.copyWith(error: null));
  }

  /// Clears all progress; rethrows storage failures.
  Future<void> resetProgress() async {
    await _repository.resetProgress();
    emit(state.copyWith(error: null));
  }

  /// Restores scores from a backup; rethrows storage failures.
  Future<void> restoreProgress(
    Map<String, int> scores, {
    bool merge = false,
  }) async {
    await _repository.restoreProgress(scores, merge: merge);
    emit(state.copyWith(error: null));
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    return super.close();
  }
}
