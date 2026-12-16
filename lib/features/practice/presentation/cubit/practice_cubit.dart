import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/result/result.dart';
import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../training/domain/entities/progress_failure.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import 'practice_state.dart';

/// Screen-scoped state machine of one practice session.
///
/// Answer submissions use the narrow answer-recording capability backed by
/// the same shared repository observed by the application training Cubit.
/// The finished stage is published only after the durable write succeeds.
@injectable
class PracticeCubit extends Cubit<PracticeState> {
  PracticeCubit(
    @factoryParam InterviewTopic topic,
    @factoryParam int initialIndex,
    QuestionAnswerRecorder answerRecorder,
  ) : _topic = topic,
      _answerRecorder = answerRecorder,
      super(
        PracticeState(index: initialIndex.clamp(0, topic.questions.length - 1)),
      );

  final InterviewTopic _topic;
  final QuestionAnswerRecorder _answerRecorder;

  bool _recording = false;

  InterviewTopic get topic => _topic;

  /// The question the session currently shows.
  InterviewQuestion get question => _topic.questions[state.index];

  /// Moves from the answer stage to the reference comparison.
  void startComparison() => emit(state.copyWith(stage: PracticeStage.compare));

  /// Moves from the comparison to the consolidation (rewrite) step.
  void startRewrite() => emit(state.copyWith(stage: PracticeStage.rewrite));

  /// Returns from the consolidation step to the reference comparison.
  void backToComparison() => emit(state.copyWith(stage: PracticeStage.compare));

  /// Advances to the next question of the topic and resets the stage to
  /// the answer step. Called by the screen only when a next question
  /// exists; leaving the session on the last question stays in the UI.
  void advance() => emit(PracticeState(index: state.index + 1));

  /// Marks the session finished after the shared AI completion operation
  /// persisted the current question.
  void completeFromChat() =>
      emit(state.copyWith(stage: PracticeStage.finished, knewAnswer: true));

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
}
