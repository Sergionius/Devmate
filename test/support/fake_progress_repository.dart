import 'dart:async';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/training/data/datasources/progress_local_datasource.dart';
import 'package:devmate/features/training/domain/entities/progress_failure.dart';
import 'package:devmate/features/training/domain/entities/training_progress.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:devmate/features/training/domain/usecases/record_answer.dart';
import 'package:devmate/features/training/domain/usecases/reset_progress.dart';
import 'package:devmate/features/training/domain/usecases/restore_progress.dart';

/// In-memory [ProgressLocalDatasource] for tests: mirrors the previous
/// storage-level fakes; [failSave] makes every write throw.
class FakeProgressDatasource implements ProgressLocalDatasource {
  Map<String, int> stored = {};
  bool failSave = false;
  bool failLoad = false;
  int loadCalls = 0;

  @override
  Future<Map<String, int>> load() async {
    loadCalls++;
    if (failLoad) throw Exception('Storage unavailable');
    return {...stored};
  }

  @override
  Future<void> save(Map<String, int> scores) async {
    if (failSave) throw Exception('Storage unavailable');
    stored = {...scores};
  }
}

/// In-memory [ProgressRepository] for tests: no storage, no queueing.
class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository({this.failSave = false, this.failLoad = false});

  bool failSave;
  bool failLoad;
  Map<String, int> stored = {};
  bool _loaded = true;

  /// Mirrors the contract's idempotent-initialization dedup separately from
  /// the mutation gate: this in-memory fake starts ready for mutations (no
  /// queueing), but still counts storage reads and coalesces the first
  /// initialization request so tests can assert read dedup and retry.
  bool _initialized = false;

  /// Storage reads performed by [load] (deliberate reloads and the first
  /// initialization); [ensureInitialized] short-circuits after success.
  int loadCalls = 0;

  TrainingProgress _progress = TrainingProgress.empty;
  final StreamController<TrainingProgress> _updates =
      StreamController<TrainingProgress>.broadcast(sync: true);

  @override
  TrainingProgress get progress => _progress;

  @override
  Stream<TrainingProgress> get updates => _updates.stream;

  void _publish(Map<String, int> scores) {
    _progress = TrainingProgress(initialScores: scores);
    _updates.add(_progress);
  }

  @override
  Future<Result<void>> load() async {
    loadCalls++;
    if (failLoad) return const Result.failure(StorageFailure.read());
    _loaded = true;
    _initialized = true;
    _progress = TrainingProgress(initialScores: {...stored});
    return Result.voidSuccess();
  }

  @override
  Future<Result<void>> ensureInitialized() async {
    if (_initialized) return Result.voidSuccess();
    return load();
  }

  Result<void> get _loadFailure => _loaded
      ? Result.voidSuccess()
      : const Result.failure(ProgressFailure.unavailable());

  Result<void> get _saveFailure => failSave
      ? const Result.failure(StorageFailure.write())
      : Result.voidSuccess();

  @override
  Future<Result<void>> recordAnswer(
    InterviewQuestion question, {
    required bool knewAnswer,
  }) async {
    final loaded = _loadFailure;
    if (loaded.isFailure) return loaded;
    final writable = _saveFailure;
    if (writable.isFailure) return writable;
    _publish(
      applyRecordedAnswer(
        _progress.scores,
        question.id,
        knewAnswer: knewAnswer,
      ),
    );
    stored = {..._progress.scores};
    return Result.voidSuccess();
  }

  @override
  Future<Result<void>> resetTopicProgress(InterviewTopic topic) async {
    final loaded = _loadFailure;
    if (loaded.isFailure) return loaded;
    final writable = _saveFailure;
    if (writable.isFailure) return writable;
    _publish(clearTopicProgress(_progress.scores, topic));
    stored = {..._progress.scores};
    return Result.voidSuccess();
  }

  @override
  Future<Result<void>> resetProgress() async {
    final loaded = _loadFailure;
    if (loaded.isFailure) return loaded;
    final writable = _saveFailure;
    if (writable.isFailure) return writable;
    _publish(const {});
    stored = {};
    return Result.voidSuccess();
  }

  @override
  Future<Result<void>> restoreProgress(
    Map<String, int> scores, {
    bool merge = false,
  }) async {
    final loaded = _loadFailure;
    if (loaded.isFailure) return loaded;
    final writable = _saveFailure;
    if (writable.isFailure) return writable;
    final incoming = sanitizeRestoredScores(scores);
    _publish(merge ? mergeScores(_progress.scores, incoming) : incoming);
    stored = {..._progress.scores};
    return Result.voidSuccess();
  }
}
