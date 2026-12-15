import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';

/// Immutable snapshot of the training progress: question id to earned score.
///
/// Scores are only ever 5 (needs review) or 10 (knew answer) — see the XP
/// rules in `../usecases/record_answer.dart`. Question ids are stable
/// catalog identifiers, so this map keys directly into the composed
/// catalog.
class TrainingProgress {
  factory TrainingProgress({Map<String, int> initialScores = const {}}) =>
      TrainingProgress._(Map.unmodifiable(initialScores));

  const TrainingProgress._(this._scores);

  static const TrainingProgress empty = TrainingProgress._({});

  final Map<String, int> _scores;

  /// Unmodifiable score snapshot.
  Map<String, int> get scores => _scores;

  /// Total XP across all answered questions.
  int get points => _scores.values.fold(0, (sum, value) => sum + value);

  /// Number of answered questions.
  int get completed => _scores.length;

  /// Answered questions inside [topic].
  int completedIn(InterviewTopic topic) => topic.questions
      .where((question) => _scores.containsKey(question.id))
      .length;

  /// Score earned for [question], or `null` when it was never answered.
  int? scoreFor(InterviewQuestion question) => _scores[question.id];
}
