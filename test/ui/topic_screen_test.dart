import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/training/presentation/cubit/topic_cubit.dart';
import 'package:devmate/features/training/presentation/screens/topic_screen.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_progress_repository.dart';

void main() {
  testWidgets('empty topic updates when a question is added manually', (
    tester,
  ) async {
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final topic = (await catalog.createTopic(
      'My topic',
      'Description',
      [],
    )).valueOrNull!;
    final progress = FakeProgressRepository();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider(
          create: (_) => TopicCubit(catalog, progress, progress, topic.id),
          child: const TopicScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Repeat topic'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    expect(
      (await catalog.appendQuestions(topic.id, [
        ('First question', 'Answer'),
      ])).isSuccess,
      isTrue,
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('First question'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('First question'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('section reset requires confirmation and keeps other topics', (
    tester,
  ) async {
    final catalog = CatalogRepositoryImpl();
    final topic = catalog.topics.first;
    final other = catalog.topics[1];
    final repository = FakeProgressRepository();
    await repository.load();
    await repository.recordAnswer(topic.questions.first, knewAnswer: true);
    await repository.recordAnswer(other.questions.first, knewAnswer: false);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider(
          create: (_) => TopicCubit(catalog, repository, repository, topic.id),
          child: const TopicScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(OutlinedButton, 'Reset topic progress');
    await tester.scrollUntilVisible(
      button,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button.first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Frontend'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.progress.completedIn(topic), 1);
    await tester.tap(button.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset topic progress').last);
    await tester.pumpAndSettle();
    expect(repository.progress.completedIn(topic), 0);
    expect(repository.progress.completedIn(other), 1);
    expect(
      catalog.topicById(topic.id)!.questions.length,
      topic.questions.length,
    );
    expect(repository.stored.keys, [other.questions.first.id]);
    expect(tester.widget<OutlinedButton>(button.first).onPressed, isNull);
  });
}
