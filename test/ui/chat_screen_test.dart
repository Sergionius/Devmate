import 'dart:async';

import 'package:devmate/core/design_system/design_system.dart';
import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/repositories/ai_settings_repository.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/repositories/chat_reply_parser_impl.dart';
import 'package:devmate/features/chat/data/repositories/chat_session_factory_impl.dart';
import 'package:devmate/features/chat/domain/entities/chat_context.dart';
import 'package:devmate/features/chat/domain/repositories/chat_reply_parser.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session_factory.dart';
import 'package:devmate/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:devmate/features/chat/presentation/screens/chat_screen.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../support/fake_progress_repository.dart';
import '../support/memory_secure_storage.dart';
import '../support/test_app.dart';
import '../support/test_chat_session.dart';

class _UnusedChatHistory implements ChatHistoryAccess {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _chatScreen({
  required String title,
  ChatContext chatContext = const NewTopicCreationContext(),
  required String systemPrompt,
  required AiSettingsRepository settingsRepository,
  required ChatSessionFactory sessionFactory,
  required ChatReplyParser replyParser,
  required String intro,
  List<String> suggestions = const [],
  String? initialQuestion,
  String? initialInput,
  ChatHistoryAccess? historyRepository,
}) {
  final catalog = CatalogRepositoryImpl(baseTopics: []);
  final progress = FakeProgressRepository();
  return BlocProvider(
    create: (_) => ChatCubit(
      ChatCubitParameters(context: chatContext, systemPrompt: systemPrompt),
      settingsRepository: settingsRepository,
      sessionFactory: sessionFactory,
      catalog: catalog,
      catalogEditor: catalog,
      progress: progress,
      answerRecorder: progress,
      historyRepository: historyRepository ?? _UnusedChatHistory(),
      replyParser: replyParser,
    )..loadSettings(),
    child: ChatScreen(
      title: title,
      intro: intro,
      suggestions: suggestions,
      initialQuestion: initialQuestion,
      initialInput: initialInput,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final configuredStorage = MemorySecureStorage()
    ..values['llm.baseUrl'] = 'https://example.com/v1'
    ..values['llm.model'] = 'test-model'
    ..values['llm.apiKey'] = 'test-key';

  LlmSettingsRepository repoWith(FlutterSecureStorage storage) =>
      LlmSettingsRepository(storage: storage);

  testWidgets('settings read failures are localized and hide raw diagnostics', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(_ThrowingSettingsStorage()),
          sessionFactory: const ChatSessionFactoryImpl(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Could not load chat settings. Check your settings and try again.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('sensitive-sentinel'), findsNothing);
  });

  testAppWidgets('chat CTA opens the AI settings section and reloads on return', (
    tester,
    harness,
  ) async {
    final catalog = CatalogRepositoryImpl();
    final progress = FakeProgressRepository();
    await progress.load();
    await harness.createApp(
      catalog: catalog,
      progressRepository: progress,
      aiSettingsRepository: LlmSettingsRepository(
        storage: MemorySecureStorage(),
      ),
      chatHistoryRepository: ChatHistoryRepository(
        openDatabase: () => databaseFactoryMemory.openDatabase('chat-cta-test'),
      ),
    );
    final router = harness.app.router;
    await tester.pumpWidget(
      MaterialApp.router(
        theme: devmateTheme(),
        routerConfig: router,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    unawaited(router.push('/chat/free'));
    // Let history load before settling: an empty history automatically creates
    // a chat, and its in-flight spinner intentionally keeps scheduling frames.
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      startsWith('/chat/free/'),
    );

    // Without a key the chat offers settings; the CTA leads straight to the
    // AI provider section, not to the overview.
    expect(find.text('Open settings'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/settings/ai');

    // Configure the provider and save.
    await tester.enterText(
      find.byType(TextField).at(0),
      'https://example.com/v1',
    );
    await tester.enterText(find.byType(TextField).at(1), 'test-model');
    await tester.ensureVisible(find.byType(TextField).at(2));
    await tester.enterText(find.byType(TextField).at(2), 'test-key');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Back to the chat: the session settings are reloaded, so the chat is
    // ready with the input field instead of the no-key CTA.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      startsWith('/chat/free/'),
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Open settings'), findsNothing);
  });
  testWidgets(
    'returning from AI settings does not retain a disposed chat session',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/chat',
        routes: [
          GoRoute(
            path: '/chat',
            builder: (context, _) => _chatScreen(
              replyParser: const ChatReplyParserImpl(),
              title: 'AI',
              systemPrompt: 'sys',
              intro: 'Intro',
              settingsRepository: repoWith(configuredStorage),
              sessionFactory: TestSessionFactory(
                (_, _) => _FakeSession('Reply'),
              ),
            ),
          ),
          GoRoute(
            path: '/settings/ai',
            builder: (context, _) => Scaffold(
              body: TextButton(
                onPressed: () => context.pop(),
                child: const Text('Back'),
              ),
            ),
          ),
          GoRoute(
            path: '/else',
            builder: (context, _) => const Scaffold(body: Text('Else')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          locale: const Locale('en'),
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('AI settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      router.go('/else');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stream ending after settings return safely releases old session',
    (tester) async {
      final active = _SlowStartSession();
      var creations = 0;
      final router = GoRouter(
        initialLocation: '/chat',
        routes: [
          GoRoute(
            path: '/chat',
            builder: (context, _) => _chatScreen(
              replyParser: const ChatReplyParserImpl(),
              title: 'AI',
              systemPrompt: 'sys',
              intro: 'Intro',
              settingsRepository: repoWith(configuredStorage),
              sessionFactory: TestSessionFactory(
                (_, _) => creations++ == 0 ? active : _FakeSession('New'),
              ),
            ),
          ),
          GoRoute(
            path: '/settings/ai',
            builder: (context, _) => Scaffold(
              body: TextButton(
                onPressed: () => context.pop(),
                child: const Text('Back'),
              ),
            ),
          ),
          GoRoute(
            path: '/else',
            builder: (context, _) => const Scaffold(body: Text('Else')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          locale: const Locale('en'),
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.tap(find.byTooltip('AI settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back'));
      await tester.pump();
      active.release();
      await tester.pumpAndSettle();
      router.go('/else');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'question chat shows the question before messaging and prefills draft',
    (tester) async {
      final session = _FakeSession('AI reply');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _chatScreen(
            replyParser: const ChatReplyParserImpl(),
            title: 'Question 1',
            systemPrompt: 'sys',
            intro: 'Intro',
            settingsRepository: repoWith(configuredStorage),
            initialQuestion: 'What is a widget?',
            initialInput: 'My draft answer',
            sessionFactory: TestSessionFactory((_, _) => session),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('What is a widget?'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'My draft answer',
      );
      expect(session.history, isEmpty);
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();
      expect(session.history.first.text, 'My draft answer');
      expect(find.text('What is a widget?'), findsOneWidget);
    },
  );

  testWidgets('ChatScreen offers settings when no key is configured', (
    tester,
  ) async {
    final repo = repoWith(MemorySecureStorage());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repo,
          sessionFactory: const ChatSessionFactoryImpl(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('API key required'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
  });

  testWidgets('mobile Enter keeps the draft; only the send button submits', (
    tester,
  ) async {
    final session = _FakeSession('Reply');
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          sessionFactory: TestSessionFactory((_, _) => session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final input = find.byType(TextField);
    expect(
      tester.widget<TextField>(input).textInputAction,
      TextInputAction.newline,
    );
    await tester.enterText(input, 'hello');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    final editable = tester.widget<EditableText>(find.byType(EditableText));
    // Raw keys in widget tests do not insert text. A platform text update
    // models the newline the real multiline keyboard commits after Enter.
    expect(editable.controller.text, 'hello');
    expect(editable.focusNode.hasFocus, isTrue);
    expect(session.history, isEmpty);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'hello\nworld',
        selection: TextSelection.collapsed(offset: 11),
      ),
    );
    await tester.pump();
    expect(editable.controller.text, 'hello\nworld');
    // Mobile keyboards deliver a newline action after inserting the character.
    await tester.testTextInput.receiveAction(TextInputAction.newline);
    await tester.pump();
    expect(editable.focusNode.hasFocus, isTrue);
    expect(editable.controller.text, 'hello\nworld');
    expect(session.history, isEmpty);
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();
    expect(session.history.first.text, 'hello\nworld');
    expect(editable.controller.text, isEmpty);
  }, skip: kIsWeb);

  // The Chrome test forces Linux to verify web shortcuts on non-macOS hosts.
  for (final platform in [TargetPlatform.macOS, TargetPlatform.linux]) {
    testWidgets(
      '${platform == TargetPlatform.macOS ? 'macOS' : 'web'} Enter sends and Shift+Enter keeps a multiline draft',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final session = _FakeSession('Reply');
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: _chatScreen(
              replyParser: const ChatReplyParserImpl(),
              title: 'AI',
              systemPrompt: 'sys',
              intro: 'Intro',
              settingsRepository: repoWith(configuredStorage),
              sessionFactory: TestSessionFactory((_, _) => session),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final input = find.byType(TextField);
        await tester.enterText(input, 'first');
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(session.history, isEmpty);
        // Raw widget-test key events do not commit characters to the text input.
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'first\nsecond',
            selection: TextSelection.collapsed(offset: 12),
          ),
        );
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(session.history, isEmpty);
        expect(
          tester.widget<TextField>(input).controller!.text,
          'first\nsecond',
        );

        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'first\nsecond',
            selection: TextSelection.collapsed(offset: 12),
            composing: TextRange(start: 6, end: 12),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(session.history, isEmpty);
        tester.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'first\nsecond',
            selection: TextSelection.collapsed(offset: 12),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(session.history.first.text, 'first\nsecond');
        expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      },
      skip: platform == TargetPlatform.macOS ? kIsWeb : !kIsWeb,
    );
  }

  testWidgets('empty input: Enter does not send or dismiss focus', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          sessionFactory: const ChatSessionFactoryImpl(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '   ');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.controller.text, '   ');
    expect(editable.focusNode.hasFocus, isTrue);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '   \n',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    await tester.pump();
    expect(editable.controller.text, '   \n');
    expect(editable.focusNode.hasFocus, isTrue);
  });

  for (final theme in [devmateTheme(), devmateLightTheme()]) {
    testWidgets(
      'markdown table cells remain legible in ${theme.brightness.name} theme',
      (tester) async {
        const reply =
            '| Variant | Time | Memory |\n'
            '| --- | --- | --- |\n'
            '| With Set | O(n) | O(n) |';
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: _chatScreen(
              replyParser: const ChatReplyParserImpl(),
              title: 'AI',
              systemPrompt: 'sys',
              intro: 'Intro',
              settingsRepository: repoWith(configuredStorage),
              sessionFactory: TestSessionFactory(
                (_, _) => _FakeSession(reply, splitChunks: false),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Compare variants');
        await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
        await tester.pumpAndSettle();
        expect(find.byType(MarkdownBody), findsWidgets);
        final markdown = tester.widget<MarkdownBody>(
          find.byType(MarkdownBody).last,
        );
        expect(markdown.data, contains('| Variant | Time | Memory |'));
        expect(find.byType(Table), findsWidgets);
        expect(
          find.textContaining('With Set', findRichText: true),
          findsWidgets,
        );
        final expected = theme.extension<DevmatePalette>()!.primary;
        expect(markdown.styleSheet!.tableHead!.color, expected);
        expect(markdown.styleSheet!.tableBody!.color, expected);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final theme in [devmateTheme(), devmateLightTheme()]) {
    testWidgets(
      'quoted replies have readable text in ${theme.brightness.name}',
      (tester) async {
        const reply =
            '> First quote\n> still quoted\n\n> Another quote\n> — Author';
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: _chatScreen(
              replyParser: const ChatReplyParserImpl(),
              title: 'AI',
              systemPrompt: 'sys',
              intro: 'Intro',
              settingsRepository: repoWith(configuredStorage),
              sessionFactory: TestSessionFactory(
                (_, _) => _FakeSession(reply, splitChunks: false),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Show quotes');
        await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
        await tester.pumpAndSettle();
        final markdown = tester.widget<MarkdownBody>(
          find.byType(MarkdownBody).last,
        );
        expect(
          markdown.styleSheet!.blockquote!.color,
          theme.extension<DevmatePalette>()!.primary,
        );
        expect(
          find.textContaining('First quote', findRichText: true),
          findsWidgets,
        );
        expect(
          find.textContaining('Another quote', findRichText: true),
          findsWidgets,
        );
        final renderedQuote = tester.widget<RichText>(
          find.textContaining('First quote', findRichText: true).first,
        );
        expect(
          _colorOfText(renderedQuote.text as TextSpan, 'First quote'),
          theme.extension<DevmatePalette>()!.primary,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('failed general-chat save keeps the typed message', (
    tester,
  ) async {
    final history = _FailingChatHistoryRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: devmateTheme(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          historyRepository: history,
          sessionFactory: const ChatSessionFactoryImpl(),
          chatContext: const FreeConversationContext(chatId: 'chat'),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Keep this question');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Keep this question',
    );
    expect(find.text('Could not save this conversation'), findsOneWidget);
  });

  testWidgets(
    'provider failures show localized errors without raw diagnostics or a save notice',
    (tester) async {
      final session = _ErroringSession();
      final repo = repoWith(configuredStorage);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _chatScreen(
            replyParser: const ChatReplyParserImpl(),
            title: 'AI',
            systemPrompt: 'sys',
            intro: 'Intro',
            settingsRepository: repo,
            sessionFactory: TestSessionFactory((_, _) => session),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'hello');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();

      // The typed error kind renders its localized explanation...
      expect(find.textContaining('Key rejected (401)'), findsWidgets);
      // ...never the raw provider diagnostic...
      expect(find.textContaining('raw provider diagnostic'), findsNothing);
      expect(find.textContaining('provider outage'), findsNothing);
      // ...and a provider failure is not misreported as a history save error.
      expect(find.text('Could not save this conversation'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('model JSON reply renders as a readable list', (tester) async {
    const reply =
        '{"questions":[{"prompt":"What is a commit?",'
        '"answer":"A snapshot of the widget tree."}]}';
    final session = _FakeSession(reply);
    final repo = repoWith(configuredStorage);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repo,
          sessionFactory: TestSessionFactory((_, _) => session),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'add questions');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(find.textContaining('What is a commit?'), findsWidgets);
    expect(find.textContaining('A snapshot of the widget tree.'), findsWidgets);
    expect(find.textContaining('"questions"'), findsNothing);
    expect(find.textContaining('"prompt"'), findsNothing);
  });

  testWidgets(
    'waiting for the first fragment shows UI-kit dots and disables input',
    (tester) async {
      final session = _SlowStartSession();
      final repo = repoWith(configuredStorage);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _chatScreen(
            replyParser: const ChatReplyParserImpl(),
            title: 'AI',
            systemPrompt: 'sys',
            intro: 'Intro',
            settingsRepository: repo,
            sessionFactory: TestSessionFactory((_, _) => session),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'hi');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();

      expect(find.byType(DevmateDotsLoader), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);

      session.release();
      await tester.pumpAndSettle();
      expect(find.byType(DevmateDotsLoader), findsNothing);
      expect(find.textContaining('partial'), findsOneWidget);
      expect(find.textContaining('answer'), findsOneWidget);

      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    },
  );

  testWidgets('reader position stays anchored when streamed reply grows', (
    tester,
  ) async {
    final session = _ScrollSession();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          sessionFactory: TestSessionFactory((_, _) => session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'new question');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    await tester.pump();
    final list = find.byType(ListView).first;
    final controller = tester.widget<ListView>(list).controller!;
    await tester.drag(list, const Offset(0, 120));
    await tester.pump(const Duration(seconds: 1));
    final oldOffset = controller.offset;
    expect(controller.position.maxScrollExtent - oldOffset, greaterThan(48));
    session.addChunk(List.filled(120, 'extended answer').join(' '));
    await tester.pump();
    expect(controller.offset, closeTo(oldOffset, 2));
    for (var i = 0; i < 10; i++) {
      session.addChunk(' Additional streaming text for chunk $i.');
      await tester.pump();
      expect(controller.offset, closeTo(oldOffset, 2));
      expect(
        controller.offset,
        lessThanOrEqualTo(controller.position.maxScrollExtent),
      );
    }
    final drag = await tester.startGesture(tester.getCenter(list));
    await drag.moveBy(const Offset(0, 55));
    await tester.pump();
    final draggingOffset = controller.offset;
    session.addChunk(List.filled(50, 'more text').join(' '));
    await tester.pump();
    await tester.pump();
    expect(controller.offset, closeTo(draggingOffset, 2));
    await drag.up();
    session.finish();
    await tester.pumpAndSettle();
  });

  testWidgets('chat follows new reply while the reader is at the bottom', (
    tester,
  ) async {
    final session = _ScrollSession();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          sessionFactory: TestSessionFactory((_, _) => session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final controller = tester
        .widget<ListView>(find.byType(ListView).first)
        .controller!;
    expect(controller.offset, closeTo(controller.position.maxScrollExtent, 2));
    await tester.enterText(find.byType(TextField), 'new question');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    session.addChunk(List.filled(40, 'streamed reply').join(' '));
    await tester.pump();
    await tester.pump();
    expect(controller.offset, closeTo(controller.position.maxScrollExtent, 2));
    session.finish();
    await tester.pumpAndSettle();
  });

  testWidgets('long outgoing message does not bounce up after sending', (
    tester,
  ) async {
    final session = _ScrollSession();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          sessionFactory: TestSessionFactory((_, _) => session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final controller = tester
        .widget<ListView>(find.byType(ListView).first)
        .controller!;
    await tester.enterText(
      find.byType(TextField),
      List.filled(90, 'A long question').join(' '),
    );
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0);
    await tester.pump();
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0);
    expect(controller.offset, closeTo(controller.position.maxScrollExtent, 2));
    await tester.pump();
    expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 1);
    for (var frame = 0; frame < 3; frame++) {
      await tester.pump();
      expect(
        controller.offset,
        closeTo(controller.position.maxScrollExtent, 2),
      );
    }
    session.finish();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'first long message stays hidden until its scroll position settles',
    (tester) async {
      final session = _SlowStartSession();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _chatScreen(
            replyParser: const ChatReplyParserImpl(),
            title: 'AI',
            systemPrompt: 'sys',
            intro: 'Intro',
            settingsRepository: repoWith(configuredStorage),
            sessionFactory: TestSessionFactory((_, _) => session),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        List.filled(90, 'Long initial message').join(' '),
      );
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      final controller = tester
          .widget<ListView>(find.byType(ListView).first)
          .controller!;
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0);
      await tester.pump();
      expect(
        controller.offset,
        closeTo(controller.position.maxScrollExtent, 2),
      );
      await tester.pump();
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 1);
      session.release();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('sending from older messages reveals the new reply', (
    tester,
  ) async {
    final session = _ScrollSession();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          sessionFactory: TestSessionFactory((_, _) => session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final list = find.byType(ListView).first;
    final controller = tester.widget<ListView>(list).controller!;
    await tester.drag(list, const Offset(0, 180));
    await tester.pump(const Duration(seconds: 1));
    expect(
      controller.position.maxScrollExtent - controller.offset,
      greaterThan(48),
    );
    await tester.enterText(find.byType(TextField), 'new question');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pump();
    await tester.pump();
    expect(controller.offset, closeTo(controller.position.maxScrollExtent, 2));
    session.finish();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'assistant links open externally and unsafe schemes are ignored',
    (tester) async {
      final launcher = _TestUrlLauncher();
      final previous = UrlLauncherPlatform.instance;
      UrlLauncherPlatform.instance = launcher;
      addTearDown(() => UrlLauncherPlatform.instance = previous);
      final session = _FakeSession('[Example](https://example.com/help)');
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _chatScreen(
            replyParser: const ChatReplyParserImpl(),
            title: 'AI',
            systemPrompt: 'sys',
            intro: 'Intro',
            settingsRepository: repoWith(configuredStorage),
            sessionFactory: TestSessionFactory((_, _) => session),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'show link');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();
      final markdown = tester.widget<MarkdownBody>(
        find.byType(MarkdownBody).last,
      );
      expect(markdown.onTapLink, isNotNull);
      await tester.tap(find.text('Example', findRichText: true));
      await tester.pump();
      expect(launcher.launched, 'https://example.com/help');
      expect(launcher.mode, PreferredLaunchMode.externalApplication);
      markdown.onTapLink!('unsafe', 'javascript:alert(1)', '');
      await tester.pump();
      expect(launcher.launches, 1);
      launcher.succeed = false;
      markdown.onTapLink!('Example', 'https://example.com/help', '');
      await tester.pumpAndSettle();
      expect(find.text("Couldn't open the link"), findsOneWidget);
    },
  );

  testWidgets('code blocks and inline code offer selectable text', (
    tester,
  ) async {
    final session = _FakeSession(
      'Use `fromJson` and `toJson`.\n\n```dart\nfinal json = await service.get();\n```',
      splitChunks: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          sessionFactory: TestSessionFactory((_, _) => session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'show example');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('fromJson', findRichText: true), findsWidgets);
    expect(find.textContaining('final json', findRichText: true), findsWidgets);
    await tester.longPress(
      find.textContaining('final json', findRichText: true).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Share'), findsWidgets);
  });

  testWidgets('failed response can be retried and message actions open', (
    tester,
  ) async {
    final session = _FailingSession();
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _chatScreen(
          replyParser: const ChatReplyParserImpl(),
          title: 'AI',
          systemPrompt: 'sys',
          intro: 'Intro',
          settingsRepository: repoWith(configuredStorage),
          sessionFactory: TestSessionFactory((_, _) => session),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'hello');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(session.history, hasLength(2));
    await tester.longPress(
      find.textContaining('Partial answer', findRichText: true).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, 'Partial');
    await tester.tap(find.byTooltip('Copy').last);
    await tester.pump();
    expect(copied, contains('Partial answer'));
    expect(copied, contains('The reply was interrupted'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(session.history, hasLength(2));
    expect(session.history.last.text, 'Recovered');
    expect(
      tester
          .widget<SelectionArea>(find.byType(SelectionArea).first)
          .contextMenuBuilder,
      isNotNull,
    );
    await tester.longPress(find.text('hello'));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Share'), findsWidgets);
    await tester.tap(find.text('Copy').last);
    await tester.pumpAndSettle();
    expect(copied, 'hello');
  });
}

Color? _colorOfText(TextSpan span, String text, [Color? inherited]) {
  final color = span.style?.color ?? inherited;
  if ((span.text ?? '').contains(text)) return color;
  for (final child in span.children ?? <TextSpan>[]) {
    if (child is TextSpan) {
      final found = _colorOfText(child, text, color);
      if (found != null) return found;
    }
  }
  return null;
}

class _TestUrlLauncher extends UrlLauncherPlatform {
  @override
  Null get linkDelegate => null;

  String? launched;
  PreferredLaunchMode? mode;
  int launches = 0;
  bool succeed = true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched = url;
    mode = options.mode;
    launches++;
    return succeed;
  }
}

class _ScrollSession extends ChangeNotifier implements TestLegacySession {
  final _history = <LlmChatMessage>[
    for (var i = 0; i < 28; i++) ...[
      LlmChatMessage(LlmRole.user, 'Archived question $i'),
      LlmChatMessage(
        LlmRole.assistant,
        'Archived reply $i, with enough text to take up room in the list.',
      ),
    ],
  ];
  final _controller = StreamController<String>();

  @override
  List<LlmChatMessage> get history => List.unmodifiable(_history);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) {
    _history
      ..add(LlmChatMessage(LlmRole.user, prompt))
      ..add(LlmChatMessage(LlmRole.assistant, ''));
    notifyListeners();
    return _controller.stream;
  }

  void addChunk(String text) {
    _history.last.text += text;
    notifyListeners();
    _controller.add(text);
  }

  void finish() {
    unawaited(_controller.close());
  }

  @override
  void dispose() {
    if (!_controller.isClosed) unawaited(_controller.close());
    super.dispose();
  }
}

class _FailingSession extends ChangeNotifier implements TestLegacySession {
  final _history = <LlmChatMessage>[];
  var attempts = 0;

  @override
  List<LlmChatMessage> get history => List.unmodifiable(_history);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    if (retry) {
      _history.removeLast();
    } else {
      _history.add(LlmChatMessage(LlmRole.user, prompt));
    }
    final answer = LlmChatMessage(LlmRole.assistant, '');
    _history.add(answer);
    notifyListeners();
    attempts++;
    if (attempts == 1) {
      answer.text = 'Partial answer';
      answer.failed = true;
      answer.errorKind = LlmErrorKind.interrupted;
    } else {
      answer.text = 'Recovered';
    }
    notifyListeners();
    yield answer.text;
  }
}

class _SlowStartSession extends ChangeNotifier implements TestLegacySession {
  final List<LlmChatMessage> _history = [];
  Completer<void>? _gate;

  @override
  List<LlmChatMessage> get history => List.unmodifiable(_history);

  void release() {
    _gate?.complete();
  }

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    _history
      ..add(LlmChatMessage(LlmRole.user, prompt))
      ..add(LlmChatMessage(LlmRole.assistant, ''));
    notifyListeners();
    _gate = Completer<void>();
    await _gate!.future;
    _history.last.text += 'partial ';
    notifyListeners();
    yield 'partial ';
    _history.last.text += 'answer';
    notifyListeners();
    yield 'answer';
  }
}

class _ThrowingSettingsStorage extends MemorySecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => throw PlatformException(
    code: 'storage-read-failed',
    message: 'sensitive-sentinel',
  );
}

class _FailingChatHistoryRepository extends ChatHistoryRepository {
  @override
  Future<Result<ChatSummary?>> get(String id) async =>
      Result.success(ChatSummary(id: id, title: '', updatedAt: DateTime.now()));

  @override
  Future<Result<List<ChatMessage>>> loadMessages(String id) async =>
      const Result.success([]);

  @override
  Future<Result<void>> saveMessages(
    String id,
    List<ChatMessage> messages,
  ) async => const Result.failure(StorageFailure.write());
}

class _ErroringSession extends ChangeNotifier implements TestLegacySession {
  final _history = <LlmChatMessage>[];

  @override
  List<LlmChatMessage> get history => List.unmodifiable(_history);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    _history
      ..add(LlmChatMessage(LlmRole.user, prompt))
      ..add(
        LlmChatMessage(LlmRole.assistant, '')
          ..failed = true
          ..errorKind = LlmErrorKind.keyRejected,
      );
    notifyListeners();
    throw Exception('raw provider diagnostic: api-key=sk-secret-123');
  }
}

class _FakeSession extends ChangeNotifier implements TestLegacySession {
  _FakeSession(this._reply, {this.splitChunks = true});

  final String _reply;
  final bool splitChunks;
  final List<LlmChatMessage> _history = [];

  @override
  List<LlmChatMessage> get history => List.unmodifiable(_history);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    _history
      ..add(LlmChatMessage(LlmRole.user, prompt))
      ..add(LlmChatMessage(LlmRole.assistant, ''));
    notifyListeners();
    for (final chunk in splitChunks ? _reply.split('|') : [_reply]) {
      _history.last.text += chunk;
      notifyListeners();
      yield chunk;
    }
  }
}
