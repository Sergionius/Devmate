import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/result/result.dart';
import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../training/domain/entities/progress_failure.dart';
import '../../../training/domain/entities/training_progress.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import 'practice_state.dart';

/// Screen-scoped state machine of one practice session.
///
/// Answer submissions use the narrow answer-recording capability backed by
/// the same shared repository observed by the application training Cubit.
/// The finished stage is published only after the durable write succeeds.
/// The cubit also observes the shared progress snapshot: it seeds the
/// displayed XP from the authoritative snapshot, mirrors incoming updates
/// into [PracticeState.points], and evaluates the Domain completion rule
/// when returning from an AI discussion.
@injectable
class PracticeCubit extends Cubit<PracticeState> {
  PracticeCubit(
    @factoryParam InterviewTopic topic,
    @factoryParam int initialIndex,
    ProgressReader progressReader,
    QuestionAnswerRecorder answerRecorder,
  ) : _topic = topic,
      _progress = progressReader,
      _answerRecorder = answerRecorder,
      super(
        PracticeState(
          index: initialIndex.clamp(0, topic.questions.length - 1),
          points: progressReader.progress.points,
        ),
      ) {
    // Shared progress updates (AI tools, backup restoration, other
    // consumers) refresh the displayed XP without touching the session.
    _progressSubscription = progressReader.updates.listen(_onProgressUpdated);
  }

  final InterviewTopic _topic;
  final ProgressReader _progress;
  final QuestionAnswerRecorder _answerRecorder;
  StreamSubscription<TrainingProgress>? _progressSubscription;

  bool _recording = false;

  InterviewTopic get topic => _topic;

  /// The question the session currently shows.
  InterviewQuestion get question => _topic.questions[state.index];

  void _onProgressUpdated(TrainingProgress progress) {
    if (isClosed) return;
    // Only the XP projection changes; stage, index, saving state, and the
    // assessment outcome of the active question are preserved.
    emit(state.copyWith(points: progress.points));
  }

  /// Moves from the answer stage to the reference comparison.
  void startComparison() => emit(state.copyWith(stage: PracticeStage.compare));

  /// Moves from the comparison to the consolidation (rewrite) step.
  void startRewrite() => emit(state.copyWith(stage: PracticeStage.rewrite));

  /// Returns from the consolidation step to the reference comparison.
  void backToComparison() => emit(state.copyWith(stage: PracticeStage.compare));

  /// Advances to the next question of the topic and resets the stage to
  /// the answer step. Called by the screen only when a next question
  /// exists; leaving the session on the last question stays in the UI.
  void advance() => emit(
    state.copyWith(
      index: state.index + 1,
      stage: PracticeStage.answer,
      knewAnswer: false,
    ),
  );

  /// Marks the session finished when the question the AI discussion was
  /// about is still the active question and the authoritative progress
  /// snapshot shows its maximum score.
  ///
  /// Returns whether the session completed. Unrelated questions never
  /// complete the active one, and a stale callback for a question that is
  /// no longer active (the session advanced on) is ignored.
  bool completeFromChat(InterviewQuestion question) {
    if (isClosed) return false;
    if (question.id != _topic.questions[state.index].id) return false;
    if (!_progress.progress.isMastered(question)) return false;
    emit(state.copyWith(stage: PracticeStage.finished, knewAnswer: true));
    return true;
  }

  /// Records the self-assessment for the current question. Concurrent
  /// submissions return a typed duplicate-action failure; unsuccessful saves
  /// never advance the session.
  Future<Result<void>> submitAssessment({required bool knewAnswer}) async {
    if (_recording || state.saving) {
      return const Result.failure(ProgressFailure.duplicateAction());
    }
    _recording = true;
    emit(state.copyWith(saving: true));
    try {
      final result = await _answerRecorder.recordAnswer(
        _topic.questions[state.index],
        knewAnswer: knewAnswer,
      );
      if (isClosed) return result;
      if (result.isFailure) {
        emit(state.copyWith(saving: false));
        return result;
      }
      emit(
        state.copyWith(
          saving: false,
          stage: PracticeStage.finished,
          knewAnswer: knewAnswer,
        ),
      );
      return result;
    } finally {
      _recording = false;
    }
  }

  /// Whether there is a question after the current one.
  bool get hasNext => state.index + 1 < _topic.questions.length;

  @override
  Future<void> close() async {
    await _progressSubscription?.cancel();
    await super.close();
  }
}
