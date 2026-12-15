import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../training/domain/entities/training_progress.dart';
import '../entities/practice_target.dart';

/// Index of the first question of [topic] without a recorded score.
///
/// When every question is already completed the session repeats from the
/// beginning: the selection falls back to index 0.
int nextUnansweredIndex(InterviewTopic topic, TrainingProgress progress) {
  final next = topic.questions.indexWhere(
    (InterviewQuestion question) => progress.scoreFor(question) == null,
  );
  return next < 0 ? 0 : next;
}

/// Where "Continue training" on the home screen should open.
///
/// Topics keep their composed catalog order: the first topic that still
/// has an unanswered question wins, opening exactly at that question.
/// When the entire catalog has been completed the session repeats from
/// the first topic that has questions at all, at index 0. Returns `null`
/// only when no topic has any questions.
PracticeTarget? nextPracticeTarget(
  List<InterviewTopic> topics,
  TrainingProgress progress,
) {
  for (final topic in topics) {
    final next = topic.questions.indexWhere(
      (InterviewQuestion question) => progress.scoreFor(question) == null,
    );
    if (next >= 0) return PracticeTarget(topic, next);
  }
  for (final topic in topics) {
    if (topic.questions.isNotEmpty) return PracticeTarget(topic, 0);
  }
  return null;
}
