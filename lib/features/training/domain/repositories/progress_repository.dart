import '../../../../core/result/result.dart';
import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../entities/training_progress.dart';

/// The read-only portion of the shared progress snapshot.
abstract interface class ProgressReader {
  TrainingProgress get progress;
  Stream<TrainingProgress> get updates;

  /// Deliberate storage reload: reads persisted scores again and publishes
  /// the refreshed snapshot. Required where a fresh read is the point
  /// (backup creation, restoration safeguards, AI progress queries); a
  /// failed reload preserves the previously published snapshot.
  Future<Result<void>> load();

  /// Idempotent initialization: performs the one-time read of persisted
  /// scores, sharing a single in-flight read between simultaneous callers.
  /// A successful attempt is remembered, so later calls succeed without
  /// rereading storage; a failed attempt clears its in-flight state so an
  /// explicit retry (startup Retry, Home retry) performs a new read.
  Future<Result<void>> ensureInitialized();
}

/// Narrow capability for recording one answer.
///
/// Concurrent duplicate submissions for the same question fail explicitly
/// rather than being persisted twice.
abstract interface class QuestionAnswerRecorder {
  Future<Result<void>> recordAnswer(
    InterviewQuestion question, {
    required bool knewAnswer,
  });
}

/// Capability for clearing progress associated with one topic.
abstract interface class ProgressResetter {
  Future<Result<void>> resetTopicProgress(InterviewTopic topic);
}

/// Single source of truth for the training progress.
///
/// The implementation owns the in-memory snapshot and persists every change
/// before publishing it: [updates] fires only after the storage write
/// completed, so an observed snapshot is always durable. Mutations are
/// serialized — concurrent calls queue instead of interleaving, so no
/// persisted change is lost. Expected failures are returned as typed results;
/// unexpected programming errors still throw.
abstract interface class ProgressRepository
    implements ProgressReader, QuestionAnswerRecorder, ProgressResetter {
  /// Clears all progress.
  Future<Result<void>> resetProgress();

  /// Restores progress from a backup. With [merge] the better score wins per
  /// question; otherwise the given scores replace all progress. Entries for
  /// questions missing from the catalog, or with an unexpected value, drop.
  Future<Result<void>> restoreProgress(
    Map<String, int> scores, {
    bool merge = false,
  });
}
