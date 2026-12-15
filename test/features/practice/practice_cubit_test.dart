import 'package:bloc_test/bloc_test.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/practice/presentation/cubit/practice_cubit.dart';
import 'package:devmate/features/practice/presentation/cubit/practice_state.dart';
import 'package:devmate/features/training/domain/entities/progress_failure.dart';
import 'package:devmate/features/training/presentation/cubit/training_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_progress_repository.dart';

void main() {
  final topic = InterviewTopic('t1', 'Topic', 'Description', [
    const InterviewQuestion('q1', 'First?', 'First answer.'),
    const InterviewQuestion('q2', 'Second?', 'Second answer.'),
  ]);

  PracticeCubit cubitOver(
    FakeProgressRepository repo, {
    int initialIndex = 0,
  }) => PracticeCubit(
    topic: topic,
    initialIndex: initialIndex,
    answerRecorder: repo,
  );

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
        const PracticeState(stage: PracticeStage.finished, knewAnswer: true),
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
        const PracticeState(stage: PracticeStage.finished),
      ],
    );

    blocTest<PracticeCubit, PracticeState>(
      'advance moves to the next question and resets the stage',
      build: () => cubitOver(FakeProgressRepository()),
      act: (cubit) async {
        await cubit.submitAssessment(knewAnswer: true);
        cubit.advance();
      },
      expect: () => [
        const PracticeState(saving: true),
        const PracticeState(stage: PracticeStage.finished, knewAnswer: true),
        const PracticeState(index: 1),
      ],
    );

    blocTest<PracticeCubit, PracticeState>(
      'completing the question through chat shows the success panel',
      build: () => cubitOver(FakeProgressRepository()),
      act: (cubit) => cubit.completeFromChat(),
      expect: () => [
        const PracticeState(stage: PracticeStage.finished, knewAnswer: true),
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
        final training = TrainingCubit(repo);
        await training.load();
        final cubit = cubitOver(repo);
        await cubit.submitAssessment(knewAnswer: false);
        // The application-scoped training cubit observes the same snapshot:
        expect(training.state.progress.points, 5);
        expect(training.state.progress.completed, 1);
        expect(repo.stored['q1'], 5);
        await cubit.close();
        await training.close();
      },
    );
  });
}
