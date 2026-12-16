import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/practice/presentation/cubit/practice_cubit.dart';
import 'package:devmate/features/practice/presentation/screens/practice_screen.dart';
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
    bool directUrl = true,
    FakeProgressRepository? progress,
  }) async {
    final effectiveProgress = progress ?? FakeProgressRepository();
    final router = GoRouter(
      initialLocation: directUrl ? '/topic/t1/practice/0' : '/topic/t1',
      routes: [
        GoRoute(
          path: '/topic/:topicId',
          builder: (context, state) => Scaffold(
            body: Center(
              child: Column(
                children: [
                  const Text('topic-page-marker'),
                  TextButton(
                    onPressed: () => context.push('/topic/t1/practice/0'),
                    child: const Text('Start practice'),
                  ),
                ],
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/topic/:topicId/practice/:index',
          builder: (context, state) => BlocProvider(
            create: (_) =>
                PracticeCubit(topic, 0, effectiveProgress, effectiveProgress),
            child: PracticeScreen(aiDisabled: aiDisabled),
          ),
        ),
        GoRoute(
          path: '/chat/question/:topicId/:index',
          builder: (context, state) => Center(
            child: Column(
              children: [
                const Text('question-chat-marker'),
                Text('draft:${state.extra ?? ''}'),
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
                TextButton(
                  onPressed: () => context.pop(),
                  child: const Text('Leave chat'),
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

  testWidgets(
    'final question exits to its topic from normal and direct entry',
    (tester) async {
      for (final directUrl in [false, true]) {
        final router = await pumpPractice(tester, directUrl: directUrl);
        if (!directUrl) await tapVisible(tester, find.text('Start practice'));
        await tester.enterText(
          find.byKey(const Key('answer-field')),
          'My answer',
        );
        await tapVisible(tester, find.text('Compare with reference'));
        await tapVisible(tester, find.text('Knew it · +10 XP'));
        await tester.pumpAndSettle();
        await tapVisible(tester, find.text('Back to topic'));
        expect(find.text('topic-page-marker'), findsOneWidget);
        expect(router.routeInformationProvider.value.uri.path, '/topic/t1');
      }
    },
  );

  testWidgets(
    'completion in chat shows success and XP on return without advancing',
    (tester) async {
      final progress = FakeProgressRepository();
      final router = await pumpPractice(tester, progress: progress);
      await tapVisible(tester, find.text('Work through it with AI'));
      await tester.tap(find.text('Complete in chat'));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.path,
        '/topic/t1/practice/0',
      );
      expect(find.text('Progress is saved on this device.'), findsOneWidget);
      // XP is rendered from the cubit state fed by the shared progress snapshot.
      expect(find.text('10 XP'), findsOneWidget);
      expect(progress.progress.scoreFor(topic.questions.first), 10);
    },
  );

  testWidgets(
    'returning from an AI discussion without completion keeps the current stage',
    (tester) async {
      await pumpPractice(tester);

      await tester.enterText(
        find.byKey(const Key('answer-field')),
        'My answer',
      );
      await tapVisible(tester, find.text('Compare with reference'));
      expect(find.text('Needs review'), findsOneWidget);

      await tapVisible(tester, find.text('Work through it with AI'));
      await tester.tap(find.text('Leave chat'));
      await tester.pumpAndSettle();

      // Still on the comparison step; no success panel, no XP earned.
      expect(find.text('Needs review'), findsOneWidget);
      expect(find.text('Progress is saved on this device.'), findsNothing);
      // The XP row stays at the top of the scrolled list; it is offstage
      // here because the comparison step never scrolls back to the top.
      expect(find.text('0 XP', skipOffstage: false), findsOneWidget);
    },
  );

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
