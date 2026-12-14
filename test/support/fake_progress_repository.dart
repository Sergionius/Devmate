import 'dart:async';

import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/training/data/datasources/progress_local_datasource.dart';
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

  @override
  Future<Map<String, int>> load() async {
    if (failLoad) throw StateError('Storage unavailable');
    return {...stored};
  }

  @override
  Future<void> save(Map<String, int> scores) async {
    if (failSave) throw StateError('Storage unavailable');
    stored = {...scores};
  }
}

/// In-memory [ProgressRepository] for tests: no storage, no queueing.
///
/// [stored] mirrors everything this fake persisted so tests can assert on
/// it; [failSave] makes every write throw to simulate unavailable storage.
class FakeProgressRepository implements ProgressRepository {
  FakeProgressRepository({this.failSave = false, this.failLoad = false});

  bool failSave;
  bool failLoad;
  Map<String, int> stored = {};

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
  Future<void> load() async {
    if (failLoad) throw StateError('Storage unavailable');
    _progress = TrainingProgress(initialScores: {...stored});
  }

  @override
  Future<bool> recordAnswer(
    InterviewQuestion question, {
    required bool knewAnswer,
  }) async {
    if (failSave) throw StateError('Storage unavailable');
    _publish(
      applyRecordedAnswer(
        _progress.scores,
        question.id,
        knewAnswer: knewAnswer,
      ),
    );
    stored = {..._progress.scores};
    return true;
  }

  @override
  Future<void> resetTopicProgress(InterviewTopic topic) async {
    if (failSave) throw StateError('Storage unavailable');
    _publish(clearTopicProgress(_progress.scores, topic));
    stored = {..._progress.scores};
  }

  @override
  Future<void> resetProgress() async {
    if (failSave) throw StateError('Storage unavailable');
    _publish(const {});
    stored = {};
  }

  @override
  Future<void> restoreProgress(
    Map<String, int> scores, {
    bool merge = false,
  }) async {
    if (failSave) throw StateError('Storage unavailable');
    final incoming = sanitizeRestoredScores(scores);
    _publish(merge ? mergeScores(_progress.scores, incoming) : incoming);
    stored = {..._progress.scores};
  }
}
