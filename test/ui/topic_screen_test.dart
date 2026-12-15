import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:devmate/features/catalog/presentation/screens/topic_screen.dart';
import 'package:devmate/features/training/presentation/cubit/training_cubit.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_progress_repository.dart';

void main() {
  testWidgets('empty topic updates when a question is added manually', (
    tester,
  ) async {
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final topic = await catalog.addUserTopic('My topic', 'Description', []);
    final model = TrainingCubit(FakeProgressRepository());
    await model.load();
    final catalogCubit = CatalogCubit(catalog);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TopicScreen(topic: topic, training: model, catalog: catalogCubit),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Repeat topic'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await catalog.addQuestionsToTopic(topic.id, [('First question', 'Answer')]);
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
    final model = TrainingCubit(repository);
    final catalogCubit = CatalogCubit(catalog);
    await model.load();
    await model.record(topic.questions.first, knewAnswer: true);
    await model.record(other.questions.first, knewAnswer: false);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TopicScreen(topic: topic, training: model, catalog: catalogCubit),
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
    expect(model.state.progress.completedIn(topic), 1);
    await tester.tap(button.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset topic progress').last);
    await tester.pumpAndSettle();
    expect(model.state.progress.completedIn(topic), 0);
    expect(model.state.progress.completedIn(other), 1);
    expect(
      catalog.topicById(topic.id)!.questions.length,
      topic.questions.length,
    );
    expect(repository.stored.keys, [other.questions.first.id]);
    expect(tester.widget<OutlinedButton>(button.first).onPressed, isNull);
  });
}
