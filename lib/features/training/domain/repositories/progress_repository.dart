import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../entities/training_progress.dart';

/// Single source of truth for the training progress.
///
/// The implementation owns the in-memory snapshot and persists every change
/// before publishing it: [updates] fires only after the storage write
/// completed, so an observed snapshot is always durable. Mutations are
/// serialized — concurrent calls queue instead of interleaving, so no
/// persisted change is lost. Failures propagate to the caller through the
/// returned futures and never change the snapshot.
abstract interface class ProgressRepository {
  /// Current in-memory snapshot (empty until [load] first completed).
  TrainingProgress get progress;

  /// Fires with the new snapshot after every applied (persisted) change.
  Stream<TrainingProgress> get updates;

  /// Reads the persisted scores into the snapshot and drops entries for
  /// questions that no longer exist in the catalog.
  Future<void> load();

  /// Records an answer: 5 XP for "needs review", 10 XP for "knew answer",
  /// best score wins — repeating the same answer never earns additional
  /// points. Returns `false` without changing anything when the question
  /// no longer exists in the catalog or the write failed.
  Future<bool> recordAnswer(
    InterviewQuestion question, {
    required bool knewAnswer,
  });

  /// Clears the scores of [topic]'s questions and keeps all other progress.
  /// Rethrows storage failures.
  Future<void> resetTopicProgress(InterviewTopic topic);

  /// Clears all progress. Rethrows storage failures.
  Future<void> resetProgress();

  /// Restores progress from a backup. With [merge] the better score wins
  /// per question, matching how repeated answers are scored; otherwise the
  /// given scores replace all progress. Entries for questions missing from
  /// the catalog, or with an unexpected value, are dropped. Rethrows
  /// storage failures.
  Future<void> restoreProgress(Map<String, int> scores, {bool merge = false});
}
