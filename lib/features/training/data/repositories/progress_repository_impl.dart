import 'dart:async';

import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../catalog/domain/repositories/catalog_repository.dart';
import '../../domain/entities/training_progress.dart';
import '../../domain/repositories/progress_repository.dart';
import '../../domain/usecases/record_answer.dart';
import '../../domain/usecases/reset_progress.dart';
import '../../domain/usecases/restore_progress.dart';
import '../datasources/progress_local_datasource.dart';

/// Local implementation of [ProgressRepository].
///
/// Owns the in-memory snapshot and serializes every mutation through
/// [_enqueueWrite]: each write persists first and only then replaces the
/// snapshot, so a failed write leaves the visible progress untouched and a
/// successfully published snapshot is always durable. After every applied
/// change the [updates] stream fires and observers re-read the snapshot
/// from the event. The queue never breaks on failures, so mutations
/// scheduled after a failing write still run.
class ProgressRepositoryImpl implements ProgressRepository {
  ProgressRepositoryImpl({
    required ProgressLocalDatasource localDatasource,
    CatalogRepository? catalogRepository,
  }) : _datasource = localDatasource,
       _catalog = catalogRepository;

  final ProgressLocalDatasource _datasource;

  /// Used to drop progress of questions that no longer exist in the
  /// catalog; `null` keeps every stored score.
  final CatalogRepository? _catalog;

  TrainingProgress _progress = TrainingProgress.empty;
  Future<void> _pendingWrite = Future<void>.value();
  bool _loaded = false;
  bool _disposed = false;
  Future<void>? _disposeFuture;

  final StreamController<TrainingProgress> _updates =
      StreamController<TrainingProgress>.broadcast(sync: true);

  @override
  TrainingProgress get progress => _progress;

  @override
  Stream<TrainingProgress> get updates => _updates.stream;

  Set<String>? get _knownIds => _catalog?.knownQuestionIds;

  /// Serializes mutations: callers queue behind [_pendingWrite] and
  /// failures never break the queue, so a failing write does not cancel
  /// the mutations scheduled after it.
  Future<T> _enqueueWrite<T>(Future<T> Function() write) {
    if (_disposed) {
      return Future<T>.error(StateError('Progress repository is disposed'));
    }
    final result = _pendingWrite.then((_) => write());
    _pendingWrite = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace stackTrace) {},
    );
    return result;
  }

  /// Publishes only after persistence completed; fires after the in-memory
  /// snapshot actually changed.
  void _publish(TrainingProgress updated) {
    _progress = updated;
    _updates.add(updated);
  }

  /// Waits for queued writes and closes the observable stream when the
  /// application container releases this repository.
  Future<void> dispose() => _disposeFuture ??= _dispose();

  Future<void> _dispose() async {
    _disposed = true;
    await _pendingWrite;
    await _updates.close();
  }

  @override
  Future<void> load() => _enqueueWrite(() async {
    final stored = await _datasource.load();
    final updated = TrainingProgress(
      initialScores: sanitizeRestoredScores(stored, knownIds: _knownIds),
    );
    _loaded = true;
    if (_sameScores(_progress.scores, updated.scores)) return;
    _publish(updated);
  });

  void _requireLoaded() {
    if (!_loaded) {
      throw StateError('Progress must load successfully before mutations');
    }
  }

  @override
  Future<bool> recordAnswer(
    InterviewQuestion question, {
    required bool knewAnswer,
  }) => _enqueueWrite(() async {
    _requireLoaded();
    final known = _knownIds;
    if (known != null && !known.contains(question.id)) return false;
    final updated = TrainingProgress(
      initialScores: applyRecordedAnswer(
        _progress.scores,
        question.id,
        knewAnswer: knewAnswer,
        knownIds: known,
      ),
    );
    await _datasource.save(updated.scores);
    _publish(updated);
    return true;
  });

  @override
  Future<void> resetTopicProgress(InterviewTopic topic) =>
      _enqueueWrite(() async {
        _requireLoaded();
        final updated = TrainingProgress(
          initialScores: clearTopicProgress(
            _progress.scores,
            topic,
            knownIds: _knownIds,
          ),
        );
        await _datasource.save(updated.scores);
        _publish(updated);
      });

  @override
  Future<void> resetProgress() => _enqueueWrite(() async {
    _requireLoaded();
    const updated = TrainingProgress.empty;
    await _datasource.save(updated.scores);
    _publish(updated);
  });

  @override
  Future<void> restoreProgress(Map<String, int> scores, {bool merge = false}) =>
      _enqueueWrite(() async {
        _requireLoaded();
        final incoming = sanitizeRestoredScores(scores, knownIds: _knownIds);
        final updated = TrainingProgress(
          initialScores: merge
              ? mergeScores(_progress.scores, incoming)
              : incoming,
        );
        await _datasource.save(updated.scores);
        _publish(updated);
      });

  static bool _sameScores(Map<String, int> a, Map<String, int> b) =>
      a.length == b.length &&
      a.entries.every((entry) => b[entry.key] == entry.value);
}
