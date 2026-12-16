import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/practice/presentation/cubit/practice_cubit.dart';
import 'package:devmate/features/practice/presentation/cubit/practice_state.dart';
import 'package:devmate/features/training/domain/entities/progress_failure.dart';
import 'package:devmate/features/training/domain/entities/training_progress.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_progress_repository.dart';

/// Progress double that tracks its stream listeners so tests can assert the
/// practice cubit releases its subscription on close.
class _TrackingProgressReader implements ProgressReader {
  int listeners = 0;
  TrainingProgress _progress = TrainingProgress.empty;

  late final StreamController<TrainingProgress> _controller =
      StreamController<TrainingProgress>.broadcast(
        sync: true,
        onListen: () => listeners++,
        onCancel: () => listeners--,
      );

  void publish(int points) {
    _progress = TrainingProgress(initialScores: {'any-question': points});
    _controller.add(_progress);
  }

  @override
  TrainingProgress get progress => _progress;

  @override
  Stream<TrainingProgress> get updates => _controller.stream;

  @override
  Future<Result<void>> ensureInitialized() async => Result.voidSuccess();

  @override
  Future<Result<void>> load() async => Result.voidSuccess();
}

void main() {
  final topic = InterviewTopic('t1', 'Topic', 'Description', [
    const InterviewQuestion('q1', 'First?', 'First answer.'),
    const InterviewQuestion('q2', 'Second?', 'Second answer.'),
  ]);

  PracticeCubit cubitOver(
    FakeProgressRepository repo, {
    int initialIndex = 0,
  }) => PracticeCubit(topic, initialIndex, repo, repo);

  group('PracticeCubit stage transitions', () {
    blocTest<PracticeCubit, PracticeState>(
      'starts at the initial index in the answer stage',
      build: () => cubitOver(FakeProgressRepository()),
      expect: () => <PracticeState>[],
    );

    blocTest<PracticeCubit, PracticeState>(
      'walks the full answer -> compare -> rewrite -> compare -> finished flow',
      build: () => cubitOver(FakeProgressRepository()),
      act: (cubit) async {
        cubit.startComparison();
        cubit.startRewrite();
        cubit.backToComparison();
        await cubit.submitAssessment(knewAnswer: true);
      },
      expect: () => [
        const PracticeState(stage: PracticeStage.compare),
        const PracticeState(stage: PracticeStage.rewrite),
        const PracticeState(stage: PracticeStage.compare),
        const PracticeState(stage: PracticeStage.compare, saving: true),
        const PracticeState(
          stage: PracticeStage.compare,
          saving: true,
          points: 10,
        ),
        const PracticeState(
          stage: PracticeStage.finished,
          knewAnswer: true,
          points: 10,
        ),
      ],
    );

    blocTest<PracticeCubit, PracticeState>(
      'a review assessment stores 5 XP and shows the continuation panel',
      build: () => cubitOver(FakeProgressRepository()),
      act: (cubit) async {
        await cubit.submitAssessment(knewAnswer: false);
      },
      expect: () => [
        const PracticeState(saving: true),
        const PracticeState(saving: true, points: 5),
        const PracticeState(stage: PracticeStage.finished, points: 5),
      ],
    );

    blocTest<PracticeCubit, PracticeState>(
      'advance moves to the next question, resets the stage, keeps XP',
      build: () => cubitOver(FakeProgressRepository()),
      act: (cubit) async {
        await cubit.submitAssessment(knewAnswer: true);
        cubit.advance();
      },
      expect: () => [
        const PracticeState(saving: true),
        const PracticeState(saving: true, points: 10),
        const PracticeState(
          stage: PracticeStage.finished,
          knewAnswer: true,
          points: 10,
        ),
        const PracticeState(index: 1, points: 10),
      ],
    );

    test('reports whether a next question exists', () {
      final cubit = cubitOver(FakeProgressRepository())..advance();
      expect(cubit.hasNext, isFalse);
      expect(cubit.question.id, 'q2');
      cubit.close();
    });

    test('rejects a submission while another one is in flight', () async {
      final cubit = cubitOver(FakeProgressRepository());
      final first = cubit.submitAssessment(knewAnswer: true);
      final second = await cubit.submitAssessment(knewAnswer: false);
      expect(second.failureOrNull, isA<ProgressFailure>());
      expect(
        (second.failureOrNull as ProgressFailure).reason,
        ProgressFailureReason.duplicateAction,
      );
      expect(await first.then((result) => result.isSuccess), isTrue);
      expect(cubit.state.knewAnswer, isTrue);
      await cubit.close();
    });
  });

  group('PracticeCubit chat completion', () {
    test(
      'completes only when the discussed question reached the maximum score',
      () async {
        final repo = FakeProgressRepository();
        final cubit = cubitOver(repo);
        // A 5 XP discussion did not master the question: no completion.
        await repo.recordAnswer(topic.questions.first, knewAnswer: false);
        expect(cubit.completeFromChat(topic.questions.first), isFalse);
        expect(cubit.state.stage, PracticeStage.answer);
        // Improving to the maximum score lets the same callback complete.
        await repo.recordAnswer(topic.questions.first, knewAnswer: true);
        expect(cubit.completeFromChat(topic.questions.first), isTrue);
        expect(cubit.state.stage, PracticeStage.finished);
        expect(cubit.state.knewAnswer, isTrue);
        await cubit.close();
      },
    );

    test(
      'an unrelated mastered question cannot complete the active one',
      () async {
        final repo = FakeProgressRepository();
        final cubit = cubitOver(repo);
        await repo.recordAnswer(topic.questions[1], knewAnswer: true);
        expect(cubit.completeFromChat(topic.questions.first), isFalse);
        expect(cubit.state.stage, PracticeStage.answer);
        await cubit.close();
      },
    );

    test(
      'a stale callback for an already advanced question is ignored',
      () async {
        final repo = FakeProgressRepository();
        final cubit = cubitOver(repo);
        await repo.recordAnswer(topic.questions.first, knewAnswer: true);
        cubit.advance();
        expect(cubit.completeFromChat(topic.questions.first), isFalse);
        expect(cubit.state.stage, PracticeStage.answer);
        expect(cubit.state.index, 1);
        await cubit.close();
      },
    );
  });

  group('PracticeCubit shared progress observation', () {
    test(
      'shows the XP of the authoritative snapshot at construction',
      () async {
        final repo = FakeProgressRepository();
        repo.stored['q1'] = 10;
        await repo.load();
        final cubit = cubitOver(repo);
        expect(cubit.state.points, 10);
        await cubit.close();
      },
    );

    test(
      'mirrors shared progress updates without touching the session',
      () async {
        final repo = FakeProgressRepository();
        final cubit = cubitOver(repo);
        cubit.startComparison();
        // Another consumer (AI tool, backup restore) records the active
        // question: XP updates, the session stage and index stay untouched.
        await repo.recordAnswer(topic.questions.first, knewAnswer: true);
        expect(cubit.state.points, 10);
        expect(cubit.state.stage, PracticeStage.compare);
        expect(cubit.state.index, 0);
        // An update for an unrelated question only moves the XP projection;
        // it can never complete the active practice question.
        await repo.recordAnswer(topic.questions[1], knewAnswer: false);
        expect(cubit.state.points, 15);
        expect(cubit.state.stage, PracticeStage.compare);
        await cubit.close();
      },
    );

    test('cancels the progress subscription when the cubit closes', () async {
      final reader = _TrackingProgressReader();
      final cubit = PracticeCubit(topic, 0, reader, FakeProgressRepository());
      expect(reader.listeners, 1);
      await cubit.close();
      // Broadcast cancellation settles asynchronously; let it run.
      for (var i = 0; i < 3; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(reader.listeners, 0);
      // A late update after close must not reach the closed cubit.
      reader.publish(10);
      expect(cubit.state.points, 0);
    });
  });

  group('PracticeCubit persistence failures', () {
    blocTest<PracticeCubit, PracticeState>(
      'a failed save keeps the session on the current question',
      build: () => cubitOver(FakeProgressRepository(failSave: true)),
      seed: () => const PracticeState(index: 1, stage: PracticeStage.compare),
      act: (cubit) async {
        await cubit.submitAssessment(knewAnswer: true);
      },
      expect: () => [
        const PracticeState(
          index: 1,
          stage: PracticeStage.compare,
          saving: true,
        ),
        const PracticeState(index: 1, stage: PracticeStage.compare),
      ],
    );

    test(
      'the session stays retryable and never advances after a failure',
      () async {
        final repo = FakeProgressRepository(failSave: true);
        final cubit = cubitOver(repo, initialIndex: 1);
        cubit.startComparison();
        final saved = await cubit.submitAssessment(knewAnswer: true);
        expect(saved.isFailure, isTrue);
        expect(cubit.state.index, 1);
        expect(cubit.state.stage, PracticeStage.compare);
        expect(cubit.state.saving, isFalse);
        expect(repo.stored, isEmpty);

        // Once storage recovers, the same submission succeeds and finishes.
        repo.failSave = false;
        expect(
          (await cubit.submitAssessment(knewAnswer: true)).isSuccess,
          isTrue,
        );
        expect(cubit.state.stage, PracticeStage.finished);
        expect(repo.stored['q2'], 10);
        await cubit.close();
      },
    );

    test(
      'records through the shared progress store, not a private one',
      () async {
        final repo = FakeProgressRepository();
        final cubit = cubitOver(repo);
        await cubit.submitAssessment(knewAnswer: false);
        // The shared repository every screen observes holds the record:
        expect(repo.progress.points, 5);
        expect(repo.progress.completed, 1);
        expect(repo.stored['q1'], 5);
        // The cubit mirrors that shared snapshot as XP for the screen.
        expect(cubit.state.points, 5);
        await cubit.close();
      },
    );
  });
}
