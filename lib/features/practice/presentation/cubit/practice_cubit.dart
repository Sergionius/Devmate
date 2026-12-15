import 'dart:async';

import 'package:bloc/bloc.dart';

import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import 'practice_state.dart';

/// Screen-scoped state machine of one practice session.
///
/// Created by the practice screen for a single topic visit and closed with
/// it; it owns no progress truth of its own: answers are submitted through
/// the shared [ProgressRepository] (the same instance the application
/// scoped training cubit observes), so recorded scores become visible
/// everywhere and no independent progress store exists. Stage transitions
/// are synchronous; the answer submission publishes the finished stage
/// only after the repository confirmed the save, so a persistence failure
/// keeps the session on the current question.
class PracticeCubit extends Cubit<PracticeState> {
  PracticeCubit({
    required InterviewTopic topic,
    required int initialIndex,
    required this._progress,
  }) : _topic = topic,
       super(
         PracticeState(
           index: initialIndex.clamp(0, topic.questions.length - 1),
         ),
       );

  final InterviewTopic _topic;
  final ProgressRepository _progress;

  bool _recording = false;

  /// Guards concurrent submissions like the previous training ViewModel:
  /// while one record is in flight the next one is rejected with `false`.
  bool get _canRecord => !_recording && !state.saving;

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

  /// Marks the session finished after the question was completed through
  /// the AI discussion (confirmed in chat): shows the success panel.
  void completeFromChat() =>
      emit(state.copyWith(stage: PracticeStage.finished, knewAnswer: true));

  /// Records the self-assessment for the current question through the
  /// shared progress repository and publishes the finished stage only
  /// after the save persisted. Returns whether the answer was saved; on
  /// failure the stage stays unchanged so the session does not advance.
  Future<bool> submitAssessment({required bool knewAnswer}) async {
    if (!_canRecord) return false;
    _recording = true;
    emit(state.copyWith(saving: true));
    try {
      final saved = await _progress.recordAnswer(
        _topic.questions[state.index],
        knewAnswer: knewAnswer,
      );
      if (isClosed) return saved;
      if (!saved) {
        emit(state.copyWith(saving: false));
        return false;
      }
      emit(
        state.copyWith(
          saving: false,
          stage: PracticeStage.finished,
          knewAnswer: knewAnswer,
        ),
      );
      return true;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(saving: false));
      return false;
    } finally {
      _recording = false;
    }
  }

  /// Whether there is a question after the current one.
  bool get hasNext => state.index + 1 < _topic.questions.length;
}
