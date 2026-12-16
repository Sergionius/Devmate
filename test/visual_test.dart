import 'package:devmate/core/design_system/design_system.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/catalog/data/datasources/question_catalog.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/chat/data/repositories/chat_reply_parser_impl.dart';
import 'package:devmate/features/chat/data/repositories/chat_session_factory_impl.dart';
import 'package:devmate/features/chat/domain/entities/chat_context.dart';
import 'package:devmate/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:devmate/features/chat/presentation/screens/chat_screen.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/home/presentation/cubit/home_cubit.dart';
import 'package:devmate/features/home/presentation/screens/home_screen.dart';
import 'package:devmate/features/practice/presentation/cubit/practice_cubit.dart';
import 'package:devmate/features/practice/presentation/screens/practice_screen.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:devmate/features/training/presentation/cubit/topic_cubit.dart';
import 'package:devmate/features/training/presentation/cubit/training_cubit.dart';
import 'package:devmate/features/training/presentation/screens/topic_screen.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

import 'support/fake_progress_repository.dart';
import 'support/memory_secure_storage.dart';

void main() {
  Future<void> pumpCompactAtLargerText(
    WidgetTester tester,
    Widget child,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: devmateTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(1.4),
          ),
          child: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('practice screen fits compact layout at larger text scale', (
    tester,
  ) async {
    final progress = FakeProgressRepository();
    final model = TrainingCubit(progress);
    await model.load();
    await pumpCompactAtLargerText(
      tester,
      RepositoryProvider<ProgressReader>.value(
        value: progress,
        child: BlocProvider(
          create: (_) => PracticeCubit(questionCatalog.first, 0, progress),
          child: const PracticeScreen(),
        ),
      ),
    );
    expect(find.byKey(const Key('answer-field')), findsOneWidget);
  });

  testWidgets('Done dismisses the answer keyboard without losing the draft', (
    tester,
  ) async {
    final progress = FakeProgressRepository();
    final model = TrainingCubit(progress);
    await model.load();
    await pumpCompactAtLargerText(
      tester,
      RepositoryProvider<ProgressReader>.value(
        value: progress,
        child: BlocProvider(
          create: (_) => PracticeCubit(questionCatalog.first, 0, progress),
          child: const PracticeScreen(),
        ),
      ),
    );
    final field = find.byKey(const Key('answer-field'));
    await tester.enterText(field, 'My draft answer');
    final textField = tester.widget<TextField>(field);
    expect(textField.textInputAction, TextInputAction.done);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(textField.controller!.text, 'My draft answer');
    expect(find.byKey(const Key('answer-field')), findsOneWidget);
  });

  testWidgets('home screen fits compact layout at larger text scale', (
    tester,
  ) async {
    final catalog = CatalogRepositoryImpl();
    final progress = FakeProgressRepository();
    await progress.load();
    await pumpCompactAtLargerText(
      tester,
      BlocProvider(
        create: (_) => HomeCubit(catalog, catalog, progress)..loadProgress(),
        child: const HomeScreen(),
      ),
    );
    await tester.scrollUntilVisible(
      find.text(catalog.topics.first.title),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(catalog.topics.first.title), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(catalog.topics.last.title),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('topic screen fits compact layout at larger text scale', (
    tester,
  ) async {
    final catalog = CatalogRepositoryImpl();
    final topic = catalog.topics.first;
    final progress = FakeProgressRepository();
    await progress.load();
    await pumpCompactAtLargerText(
      tester,
      BlocProvider(
        create: (_) => TopicCubit(catalog, progress, progress, topic.id),
        child: const TopicScreen(),
      ),
    );
    expect(find.text(topic.title), findsOneWidget);
  });

  testWidgets('chat screen fits compact layout at larger text scale', (
    tester,
  ) async {
    final storage = MemorySecureStorage()
      ..values['llm.baseUrl'] = 'https://example.com/v1'
      ..values['llm.model'] = 'test-model'
      ..values['llm.apiKey'] = 'test-key';
    final settings = LlmSettingsRepository(storage: storage);
    final catalog = CatalogRepositoryImpl();
    final progress = FakeProgressRepository();
    final history = ChatHistoryRepository(
      openDatabase: () => databaseFactoryMemory.openDatabase('visual-chat'),
    );
    await pumpCompactAtLargerText(
      tester,
      BlocProvider(
        create: (_) => ChatCubit(
          const ChatCubitParameters(
            context: NewTopicCreationContext(),
            systemPrompt: 'sys',
          ),
          settingsRepository: settings,
          sessionFactory: const ChatSessionFactoryImpl(),
          catalog: catalog,
          catalogEditor: catalog,
          progress: progress,
          answerRecorder: progress,
          historyRepository: history,
          replyParser: const ChatReplyParserImpl(),
        )..loadSettings(),
        child: const ChatScreen(
          title: 'AI',
          intro: 'Intro',
          suggestions: ['First suggestion', 'Second suggestion'],
        ),
      ),
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('First suggestion'), findsOneWidget);
  });
}
