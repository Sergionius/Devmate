import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/practice/presentation/cubit/practice_cubit.dart';
import 'package:devmate/features/practice/presentation/screens/practice_screen.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:devmate/features/training/presentation/cubit/training_cubit.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_progress_repository.dart';

void main() {
  final topic = InterviewTopic('t1', 'Topic', 'Description', [
    const InterviewQuestion('q1', 'Question?', 'Reference.'),
  ]);

  Future<GoRouter> pumpPractice(
    WidgetTester tester, {
    bool aiDisabled = false,
    TrainingCubit? training,
    FakeProgressRepository? progress,
  }) async {
    final effectiveProgress = progress ?? FakeProgressRepository();
    final router = GoRouter(
      initialLocation: '/topic/t1/practice/0',
      routes: [
        GoRoute(
          path: '/topic/:topicId/practice/:index',
          builder: (context, state) => RepositoryProvider<ProgressReader>.value(
            value: effectiveProgress,
            child: BlocProvider(
              create: (_) => PracticeCubit(topic, 0, effectiveProgress),
              child: PracticeScreen(aiDisabled: aiDisabled),
            ),
          ),
        ),
        GoRoute(
          path: '/chat/question/:topicId/:index',
          builder: (context, state) => Center(
            child: Column(
              children: [
                const Text('question-chat-marker'),
                Text('draft:${state.extra ?? ''}'),
                if (training != null)
                  TextButton(
                    onPressed: () async {
                      final result = await effectiveProgress.recordAnswer(
                        topic.questions.first,
                        knewAnswer: true,
                      );
                      if (result.isSuccess && context.mounted) {
                        context.pop();
                      }
                    },
                    child: const Text('Complete in chat'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'the comparison step offers an AI walkthrough button that opens chat',
    (tester) async {
      await pumpPractice(tester);

      await tester.enterText(
        find.byKey(const Key('answer-field')),
        'My answer',
      );
      await tapVisible(tester, find.text('Compare with reference'));

      expect(find.text('Needs review'), findsOneWidget);

      await tapVisible(tester, find.text('Work through it with AI'));
      expect(find.text('question-chat-marker'), findsOneWidget);
      expect(find.text('draft:My answer'), findsOneWidget);
    },
  );

  testWidgets('the needs-review step also offers an AI walkthrough button', (
    tester,
  ) async {
    await pumpPractice(tester);

    await tester.enterText(find.byKey(const Key('answer-field')), 'My answer');
    await tapVisible(tester, find.text('Compare with reference'));
    expect(find.text('Needs review'), findsOneWidget);
    await tapVisible(tester, find.text('Needs review'));

    expect(find.byKey(const Key('rewrite-field')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('rewrite-field')),
      'Rewrite draft',
    );
    await tapVisible(tester, find.text('Work through it with AI'));
    expect(find.text('question-chat-marker'), findsOneWidget);
    expect(find.text('draft:Rewrite draft'), findsOneWidget);
  });

  testWidgets('completion in chat shows success on return without advancing', (
    tester,
  ) async {
    final progress = FakeProgressRepository();
    final training = TrainingCubit(progress);
    await training.load();
    final router = await pumpPractice(
      tester,
      training: training,
      progress: progress,
    );
    await tapVisible(tester, find.text('Work through it with AI'));
    await tester.tap(find.text('Complete in chat'));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/topic/t1/practice/0',
    );
    expect(find.text('Progress is saved on this device.'), findsOneWidget);
    expect(training.state.progress.scoreFor(topic.questions.first), 10);
  });

  testWidgets('the AI walkthrough button is hidden when AI is disabled', (
    tester,
  ) async {
    await pumpPractice(tester, aiDisabled: true);

    expect(find.text('Work through it with AI'), findsNothing);

    await tester.enterText(find.byKey(const Key('answer-field')), 'My answer');
    await tapVisible(tester, find.text('Compare with reference'));
    await tapVisible(tester, find.text('Needs review'));

    expect(find.text('Work through it with AI'), findsNothing);
    expect(find.text('question-chat-marker'), findsNothing);
  });
}
