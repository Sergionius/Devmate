import 'dart:async';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../catalog/domain/entities/interview_question.dart';
import '../../../catalog/domain/entities/interview_topic.dart';
import '../../../catalog/domain/repositories/catalog_reader.dart';
import '../../domain/entities/progress_failure.dart';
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
/// change the [updates] stream fires and observers re-read the snapshot.
class ProgressRepositoryImpl implements ProgressRepository {
  ProgressRepositoryImpl({
    required ProgressLocalDatasource localDatasource,
    CatalogReader? catalogRepository,
  }) : _datasource = localDatasource,
       _catalog = catalogRepository;

  final ProgressLocalDatasource _datasource;

  /// Used to drop progress of questions that no longer exist in the
  /// catalog; `null` keeps every stored score.
  final CatalogReader? _catalog;

  TrainingProgress _progress = TrainingProgress.empty;
  Future<void> _pendingWrite = Future<void>.value();
  bool _loaded = false;

  /// In-flight idempotent initialization shared by simultaneous
  /// [ensureInitialized] callers; cleared on completion so a failed attempt
  /// can be retried with a new read.
  Future<Result<void>>? _initialization;
  bool _disposed = false;
  final Set<String> _recordingQuestionIds = {};
  Future<void>? _disposeFuture;

  final StreamController<TrainingProgress> _updates =
      StreamController<TrainingProgress>.broadcast(sync: true);

  @override
  TrainingProgress get progress => _progress;

  @override
  Stream<TrainingProgress> get updates => _updates.stream;

  Set<String>? get _knownIds => _catalog?.knownQuestionIds;

  /// Serializes operations. Failures never break the queue, so a failed
  /// write does not cancel later mutations.
  Future<Result<T>> _enqueueWrite<T>(Future<Result<T>> Function() operation) {
    if (_disposed) {
      return Future.value(const Result.failure(StorageFailure.unavailable()));
    }
    final result = _pendingWrite.then((_) => operation());
    _pendingWrite = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace stackTrace) {},
    );
    return result;
  }

  /// Publishes only after persistence completed.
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
  Future<Result<void>> load() => _enqueueWrite(_readStorage);

  @override
  Future<Result<void>> ensureInitialized() {
    final inFlight = _initialization;
    if (inFlight != null) return inFlight;
    if (_loaded) return Future<Result<void>>.value(Result.voidSuccess());
    final operation = _enqueueWrite(_readStorage);
    // A failed attempt clears its in-flight state so an explicit retry
    // performs a new read; success is remembered by [_loaded]. The shared
    // future stays handled even when a fire-and-forget caller (startup
    // initialization) drops the result — a failure then remains observable
    // on Home's own retry path — while awaiting callers still receive
    // unexpected programming errors.
    _initialization = operation.whenComplete(() => _initialization = null);
    _initialization!.ignore();
    return _initialization!;
  }

  /// Serialized read shared by deliberate reloads and initialization: a
  /// failed read returns a typed failure and leaves the previously published
  /// snapshot (and any stored data) untouched.
  Future<Result<void>> _readStorage() async {
    try {
      final stored = await _datasource.load();
      final updated = TrainingProgress(
        initialScores: sanitizeRestoredScores(stored, knownIds: _knownIds),
      );
      _loaded = true;
      if (!_sameScores(_progress.scores, updated.scores)) _publish(updated);
      return Result.voidSuccess();
    } on Exception {
      return const Result.failure(StorageFailure.read());
    }
  }

  Result<void> _requireLoaded() => _loaded
      ? Result.voidSuccess()
      : const Result.failure(ProgressFailure.unavailable());

  @override
  Future<Result<void>> recordAnswer(
    InterviewQuestion question, {
    required bool knewAnswer,
  }) {
    if (!_recordingQuestionIds.add(question.id)) {
      return Future.value(
        const Result.failure(ProgressFailure.duplicateAction()),
      );
    }
    final operation = _enqueueWrite(() async {
      final loaded = _requireLoaded();
      if (loaded.isFailure) return loaded;
      final known = _knownIds;
      if (known != null && !known.contains(question.id)) {
        return const Result.failure(ProgressFailure.questionDeleted());
      }
      final updated = TrainingProgress(
        initialScores: applyRecordedAnswer(
          _progress.scores,
          question.id,
          knewAnswer: knewAnswer,
          knownIds: known,
        ),
      );
      try {
        await _datasource.save(updated.scores);
      } on Exception {
        return const Result.failure(StorageFailure.write());
      }
      _publish(updated);
      return Result.voidSuccess();
    });
    return operation.whenComplete(
      () => _recordingQuestionIds.remove(question.id),
    );
  }

  @override
  Future<Result<void>> resetTopicProgress(InterviewTopic topic) =>
      _enqueueWrite(() async {
        final loaded = _requireLoaded();
        if (loaded.isFailure) return loaded;
        final updated = TrainingProgress(
          initialScores: clearTopicProgress(
            _progress.scores,
            topic,
            knownIds: _knownIds,
          ),
        );
        try {
          await _datasource.save(updated.scores);
        } on Exception {
          return const Result.failure(StorageFailure.write());
        }
        _publish(updated);
        return Result.voidSuccess();
      });

  @override
  Future<Result<void>> resetProgress() => _enqueueWrite(() async {
    final loaded = _requireLoaded();
    if (loaded.isFailure) return loaded;
    const updated = TrainingProgress.empty;
    try {
      await _datasource.save(updated.scores);
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
    _publish(updated);
    return Result.voidSuccess();
  });

  @override
  Future<Result<void>> restoreProgress(
    Map<String, int> scores, {
    bool merge = false,
  }) => _enqueueWrite(() async {
    final loaded = _requireLoaded();
    if (loaded.isFailure) return loaded;
    final incoming = sanitizeRestoredScores(scores, knownIds: _knownIds);
    final updated = TrainingProgress(
      initialScores: merge ? mergeScores(_progress.scores, incoming) : incoming,
    );
    try {
      await _datasource.save(updated.scores);
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
    _publish(updated);
    return Result.voidSuccess();
  });

  static bool _sameScores(Map<String, int> a, Map<String, int> b) =>
      a.length == b.length &&
      a.entries.every((entry) => b[entry.key] == entry.value);
}
