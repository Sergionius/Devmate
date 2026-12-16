// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/features/catalog/data/datasources/question_catalog.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:devmate/features/training/data/repositories/progress_repository_impl.dart';
import 'package:devmate/features/training/domain/entities/progress_failure.dart';
import 'package:devmate/features/training/presentation/cubit/training_cubit.dart';
import 'package:devmate/features/training/presentation/cubit/training_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_progress_repository.dart';

class DelayedProgressDatasource extends FakeProgressDatasource {
  final gate = Completer<void>();
  @override
  Future<void> save(Map<String, int> scores) async {
    if (scores.isNotEmpty) await gate.future;
    await super.save(scores);
  }
}

class PausedLoadDatasource extends FakeProgressDatasource {
  final loadStarted = Completer<void>();
  final resumeLoad = Completer<void>();

  @override
  Future<Map<String, int>> load() async {
    loadStarted.complete();
    await resumeLoad.future;
    return super.load();
  }
}

class ErroringLoadDatasource extends FakeProgressDatasource {
  @override
  Future<Map<String, int>> load() async => throw StateError('bug');
}

class PausedResetDatasource extends FakeProgressDatasource {
  final resume = Completer<void>();
  bool pauseEmpty = true;
  int saveCalls = 0;

  @override
  Future<void> save(Map<String, int> scores) async {
    if (scores.isEmpty && pauseEmpty) await resume.future;
    saveCalls++;
    await super.save(scores);
  }
}

TrainingCubit cubitOver(
  FakeProgressDatasource datasource, {
  CatalogRepository? catalog,
}) => TrainingCubit(
  ProgressRepositoryImpl(
    localDatasource: datasource,
    catalogRepository: catalog,
  ),
);

void main() {
  final question = questionCatalog.first.questions.first;
  test('saves progress and does not farm points on repeats', () async {
    final datasource = FakeProgressDatasource();
    final cubit = cubitOver(datasource);
    await cubit.load();
    expect((await cubit.record(question, knewAnswer: false)).isSuccess, isTrue);
    expect(cubit.state.progress.points, 5);
    expect((await cubit.record(question, knewAnswer: false)).isSuccess, isTrue);
    expect(cubit.state.progress.points, 5);
    expect((await cubit.record(question, knewAnswer: true)).isSuccess, isTrue);
    expect(cubit.state.progress.points, 10);
    expect((await cubit.record(question, knewAnswer: false)).isSuccess, isTrue);
    expect(cubit.state.progress.points, 10);
    expect(cubit.state.progress.completed, 1);
    expect(datasource.stored[question.id], 10);
  });

  test(
    'mutations wait for initial load and preserve historical scores',
    () async {
      final datasource = PausedLoadDatasource()
        ..stored = {'historical-question': 5};
      final cubit = cubitOver(datasource);
      final loading = cubit.load();
      await datasource.loadStarted.future;

      final recording = cubit.record(question, knewAnswer: true);
      datasource.resumeLoad.complete();
      await loading;
      expect((await recording).isSuccess, isTrue);
      expect(datasource.stored, {'historical-question': 5, question.id: 10});
      expect(cubit.state.progress.scores, datasource.stored);
    },
  );

  test('a queued record reports failure when its initial load fails', () async {
    final datasource = PausedLoadDatasource()
      ..stored = {'historical-question': 5}
      ..failLoad = true;
    final cubit = cubitOver(datasource);
    final loading = cubit.load();
    await datasource.loadStarted.future;

    final recording = cubit.record(question, knewAnswer: true);
    datasource.resumeLoad.complete();
    await loading;

    final result = await recording;
    expect(result.failureOrNull, isA<ProgressFailure>());
    expect(
      (result.failureOrNull as ProgressFailure).reason,
      ProgressFailureReason.unavailable,
    );
    expect(cubit.state.error, isNotNull);
    expect(datasource.stored, {'historical-question': 5});
  });

  test(
    'failed initial load blocks destructive writes until retry succeeds',
    () async {
      final datasource = FakeProgressDatasource()
        ..stored = {'historical-question': 5}
        ..failLoad = true;
      final repository = ProgressRepositoryImpl(localDatasource: datasource);
      final cubit = TrainingCubit(repository);
      await cubit.load();

      expect((await repository.resetProgress()).isFailure, isTrue);
      expect(datasource.stored, {'historical-question': 5});

      datasource.failLoad = false;
      await cubit.load();
      await repository.resetProgress();
      expect(datasource.stored, isEmpty);
    },
  );

  test('repository rejects a duplicate in-flight question answer', () async {
    final datasource = DelayedProgressDatasource();
    final repository = ProgressRepositoryImpl(localDatasource: datasource);
    await repository.load();
    final first = repository.recordAnswer(question, knewAnswer: true);
    final duplicate = await repository.recordAnswer(
      question,
      knewAnswer: false,
    );
    expect(duplicate.failureOrNull, isA<ProgressFailure>());
    expect(
      (duplicate.failureOrNull as ProgressFailure).reason,
      ProgressFailureReason.duplicateAction,
    );
    datasource.gate.complete();
    expect((await first).isSuccess, isTrue);
    expect(datasource.stored[question.id], 10);
    await repository.dispose();
  });

  test('reset waits for in-flight score save and clears it', () async {
    final datasource = DelayedProgressDatasource();
    final cubit = cubitOver(datasource);
    await cubit.load();
    final recording = cubit.record(question, knewAnswer: true);
    final resetting = cubit.resetProgress();
    expect(
      (await cubit.record(question, knewAnswer: false)).failureOrNull,
      isA<ProgressFailure>(),
    );
    datasource.gate.complete();
    await recording;
    await resetting;
    expect(datasource.stored, isEmpty);
    expect(cubit.state.progress.completed, 0);
  });

  test('record during reset is queued and persists after reset', () async {
    final datasource = PausedResetDatasource();
    final cubit = cubitOver(datasource);
    await cubit.load();
    final reset = cubit.resetProgress();
    final recorded = cubit.record(question, knewAnswer: true);
    datasource.resume.complete();
    await reset;
    expect((await recorded).isSuccess, isTrue);
    expect(datasource.stored[question.id], 10);
    expect(cubit.state.error, isNull);
  });

  test('concurrent resets are not silently dropped', () async {
    final datasource = PausedResetDatasource();
    final cubit = cubitOver(datasource);
    await cubit.load();
    final global = cubit.resetProgress();
    final topic = cubit.resetTopicProgress(questionCatalog.first);
    datasource.resume.complete();
    await Future.wait([global, topic]);
    expect(datasource.saveCalls, 2);
    expect(datasource.stored, isEmpty);
  });

  test(
    'resetTopicProgress clears only selected topic, persists and reloads',
    () async {
      final datasource = FakeProgressDatasource();
      final cubit = cubitOver(datasource);
      await cubit.load();
      final first = questionCatalog.first;
      final other = questionCatalog[1];
      await cubit.record(first.questions.first, knewAnswer: true);
      await cubit.record(first.questions[1], knewAnswer: false);
      await cubit.record(other.questions.first, knewAnswer: true);

      await cubit.resetTopicProgress(first);
      expect(cubit.state.progress.completedIn(first), 0);
      expect(cubit.state.progress.completedIn(other), 1);
      expect(cubit.state.progress.points, 10);
      expect(datasource.stored.keys, [other.questions.first.id]);
      final reloaded = cubitOver(datasource);
      await reloaded.load();
      expect(reloaded.state.progress.completedIn(first), 0);
      expect(reloaded.state.progress.completedIn(other), 1);
    },
  );

  test('reset prunes scores for questions deleted mid-session', () async {
    final datasource = FakeProgressDatasource();
    final catalog = CatalogRepositoryImpl();
    final cubit = cubitOver(datasource, catalog: catalog);
    await cubit.load();
    final deleted = catalog.topics.first.questions.first;
    final kept = catalog.topics[1].questions.first;
    await cubit.record(deleted, knewAnswer: true);
    await cubit.record(kept, knewAnswer: false);
    await catalog.deleteQuestion(deleted.id);
    await cubit.resetTopicProgress(catalog.topics[2]);
    expect(datasource.stored.keys, [kept.id]);
    expect(cubit.state.progress.completed, 1);
  });

  test('record cannot recreate orphan for deleted question', () async {
    final datasource = FakeProgressDatasource();
    final catalog = CatalogRepositoryImpl();
    final cubit = cubitOver(datasource, catalog: catalog);
    await cubit.load();
    final deleted = catalog.topics.first.questions.first;
    await catalog.deleteQuestion(deleted.id);
    expect(
      (await cubit.record(deleted, knewAnswer: true)).failureOrNull,
      isA<ProgressFailure>(),
    );
    expect(datasource.stored, isEmpty);
    expect(cubit.state.progress.completed, 0);
    expect(cubit.state.error, TrainingError.questionDeleted);
  });

  test('does not report unsaved progress', () async {
    final datasource = FakeProgressDatasource()..failSave = true;
    final cubit = cubitOver(datasource);
    await cubit.load();
    expect((await cubit.record(question, knewAnswer: true)).isFailure, isTrue);
    expect(cubit.state.progress.points, 0);
    expect(cubit.state.error, isNotNull);
    expect(cubit.state.saving, isFalse);
  });

  test('restore without merge replaces all progress', () async {
    final datasource = FakeProgressDatasource();
    final cubit = cubitOver(datasource);
    await cubit.load();
    await cubit.record(question, knewAnswer: false);

    await cubit.restoreProgress({'other-1': 10});
    expect(cubit.state.progress.scoreFor(question), isNull);
    expect(cubit.state.progress.points, 10);
    expect(datasource.stored, {'other-1': 10});
  });

  test('restore with merge keeps the better score per question', () async {
    final datasource = FakeProgressDatasource();
    final cubit = cubitOver(datasource);
    await cubit.load();
    await cubit.record(question, knewAnswer: true);

    await cubit.restoreProgress({question.id: 5, 'new-1': 5}, merge: true);
    expect(cubit.state.progress.scoreFor(question), 10);
    expect(cubit.state.progress.scores['new-1'], 5);
    expect(datasource.stored[question.id], 10);
  });

  test('restore drops entries for deleted questions', () async {
    final datasource = FakeProgressDatasource();
    final catalog = CatalogRepositoryImpl();
    final cubit = cubitOver(datasource, catalog: catalog);
    await cubit.load();
    final deleted = catalog.topics.first.questions.first;
    final kept = catalog.topics[1].questions.first;
    await catalog.deleteQuestion(deleted.id);

    await cubit.restoreProgress({deleted.id: 10, kept.id: 5});
    expect(datasource.stored, {kept.id: 5});
    expect(cubit.state.progress.completed, 1);
  });

  test('restore reports persistence failures instead of saving', () async {
    final datasource = FakeProgressDatasource();
    final cubit = cubitOver(datasource);
    await cubit.load();
    await cubit.record(question, knewAnswer: true);
    datasource.failSave = true;

    expect((await cubit.restoreProgress({'x': 5})).isFailure, isTrue);
    expect(cubit.state.progress.scoreFor(question), 10);
    expect(datasource.stored[question.id], 10);
  });

  test('load failure reports progressLoad and keeps defaults', () async {
    final datasource = FakeProgressDatasource()..failLoad = true;
    final cubit = cubitOver(datasource);
    final result = await cubit.load();

    expect(result.failureOrNull, isA<StorageFailure>());
    expect(cubit.state.loading, isFalse);
    expect(cubit.state.error, TrainingError.progressLoad);
    expect(cubit.state.progress.completed, 0);
  });

  test(
    'load preserves programming errors instead of mapping them to storage',
    () async {
      final repository = ProgressRepositoryImpl(
        localDatasource: ErroringLoadDatasource(),
      );
      await expectLater(repository.load(), throwsStateError);
      await repository.dispose();
    },
  );

  test('simultaneous initialization requests share one storage read', () async {
    final datasource = PausedLoadDatasource()
      ..stored = {'historical-question': 5};
    final repository = ProgressRepositoryImpl(localDatasource: datasource);
    final first = repository.ensureInitialized();
    final second = repository.ensureInitialized();
    await datasource.loadStarted.future;

    datasource.resumeLoad.complete();
    expect((await first).isSuccess, isTrue);
    expect((await second).isSuccess, isTrue);
    // Both requests observed the same in-flight read: exactly one storage
    // access, like a single startup initialization.
    expect(datasource.loadCalls, 1);
    expect(repository.progress.scores, {'historical-question': 5});
    await repository.dispose();
  });

  test(
    'successful initialization is reused without rereading storage',
    () async {
      final datasource = FakeProgressDatasource()..stored = {'q1': 5};
      final repository = ProgressRepositoryImpl(localDatasource: datasource);
      expect((await repository.ensureInitialized()).isSuccess, isTrue);
      expect(repository.progress.scores, {'q1': 5});

      // Persisted data changes after initialization; the idempotent request
      // returns the existing successful result instead of rereading.
      datasource.stored = {'q1': 5, 'q2': 10};
      expect((await repository.ensureInitialized()).isSuccess, isTrue);
      expect(repository.progress.scores, {'q1': 5});
      expect(datasource.loadCalls, 1);

      // The deliberate reload is the operation that rereads and publishes.
      expect((await repository.load()).isSuccess, isTrue);
      expect(repository.progress.scores, {'q1': 5, 'q2': 10});
      expect(datasource.loadCalls, 2);
      await repository.dispose();
    },
  );

  test(
    'failed initialization clears its in-flight state so a retry reads again',
    () async {
      final datasource = FakeProgressDatasource()
        ..stored = {'historical-question': 5}
        ..failLoad = true;
      final repository = ProgressRepositoryImpl(localDatasource: datasource);

      expect(
        (await repository.ensureInitialized()).failureOrNull,
        isA<StorageFailure>(),
      );
      expect(repository.progress.scores, isEmpty);

      datasource.failLoad = false;
      expect((await repository.ensureInitialized()).isSuccess, isTrue);
      expect(datasource.loadCalls, 2);
      expect(repository.progress.scores, {'historical-question': 5});
      await repository.dispose();
    },
  );

  test(
    'a failed deliberate refresh keeps the published durable snapshot',
    () async {
      final datasource = FakeProgressDatasource()..stored = {'q1': 5};
      final repository = ProgressRepositoryImpl(localDatasource: datasource);
      expect((await repository.ensureInitialized()).isSuccess, isTrue);

      datasource
        ..stored = {'q1': 5, 'q2': 10}
        ..failLoad = true;
      expect((await repository.load()).failureOrNull, isA<StorageFailure>());
      // The previously published snapshot stays durable; no implicit
      // destructive recovery to an empty or partial snapshot.
      expect(repository.progress.scores, {'q1': 5});
      expect(datasource.stored, {'q1': 5, 'q2': 10});

      datasource.failLoad = false;
      expect((await repository.load()).isSuccess, isTrue);
      expect(repository.progress.scores, {'q1': 5, 'q2': 10});
      await repository.dispose();
    },
  );

  test(
    'initialization and recorded answers share the serialized queue',
    () async {
      final datasource = PausedLoadDatasource()
        ..stored = {'historical-question': 5};
      final repository = ProgressRepositoryImpl(localDatasource: datasource);
      final initializing = repository.ensureInitialized();
      await datasource.loadStarted.future;

      final recording = repository.recordAnswer(question, knewAnswer: true);
      datasource.resumeLoad.complete();
      expect((await initializing).isSuccess, isTrue);
      expect((await recording).isSuccess, isTrue);
      expect(datasource.stored, {'historical-question': 5, question.id: 10});
      expect(repository.progress.scores, datasource.stored);
      await repository.dispose();
    },
  );

  test('catalog has 10 topics x 12 questions with unique ids and answers', () {
    final ids = <String>{};
    expect(questionCatalog.length, 10);
    for (final topic in questionCatalog) {
      expect(topic.questions.length, 12);
      for (final question in topic.questions) {
        expect(ids.add(question.id), isTrue);
        expect(question.prompt.trim(), isNotEmpty);
        expect(question.answer.trim(), isNotEmpty);
      }
    }
  });

  test('load cleans up scores of removed questions', () async {
    final datasource = FakeProgressDatasource();
    datasource.stored = {'fe-1': 10, 'deleted-junk': 5};
    final catalog = CatalogRepositoryImpl();
    final cubit = cubitOver(datasource, catalog: catalog);
    await cubit.load();

    expect(cubit.state.progress.completed, 1);
    expect(cubit.state.progress.points, 10);
    expect(cubit.state.loading, isFalse);
  });
}
