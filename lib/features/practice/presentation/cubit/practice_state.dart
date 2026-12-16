import 'package:freezed_annotation/freezed_annotation.dart';

part 'practice_state.freezed.dart';

/// Stages of one practice session, mirroring the previous widget-local
/// `_Stage` enum: write an answer, compare it with the reference, review
/// the weak spots in your own words, or finish the question.
enum PracticeStage { answer, compare, rewrite, finished }

/// Immutable presentation state of one practice session.
///
/// A session covers a single topic: [index] is the question currently
/// shown, [stage] is the step of the answer flow for that question, and
/// [knewAnswer] selects the success title of the finished panel. [saving]
/// is `true` while an answer record is in flight. [points] mirrors the XP
/// of the authoritative shared progress snapshot so the screen renders it
/// from this state; answer drafts and the rewrite draft stay in the
/// screen's text controllers and never enter this state.
@freezed
abstract class PracticeState with _$PracticeState {
  const factory PracticeState({
    @Default(0) int index,
    @Default(PracticeStage.answer) PracticeStage stage,
    @Default(false) bool knewAnswer,
    @Default(false) bool saving,
    @Default(0) int points,
  }) = _PracticeState;
}
