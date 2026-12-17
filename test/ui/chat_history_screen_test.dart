import 'package:devmate/core/design_system/design_system.dart';
import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/mappers/chat_message_mapper.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:devmate/features/chat_history/presentation/cubit/chat_history_cubit.dart';
import 'package:devmate/features/chat_history/presentation/screens/chat_history_screen.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

import '../support/result_helpers.dart';

Widget _historyScreen(ChatHistoryRepository history) => BlocProvider(
  create: (_) => ChatHistoryCubit(history)..load(),
  child: const ChatHistoryScreen(),
);

void main() {
  testWidgets('empty history opens a new chat and back does not loop', (
    tester,
  ) async {
    final history = ChatHistoryRepository(
      openDatabase: () => databaseFactoryMemory.openDatabase('empty-history'),
    );
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/chat/free'),
              child: const Text('Open chats'),
            ),
          ),
        ),
        GoRoute(path: '/chat/free', builder: (_, _) => _historyScreen(history)),
        GoRoute(
          path: '/chat/free/:chatId',
          builder: (_, _) => const Scaffold(body: Text('Conversation')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: devmateTheme(),
        routerConfig: router,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.tap(find.text('Open chats'));
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Conversation'), findsOneWidget);
    final id = GoRouterState.of(tester.element(find.text('Conversation')))
        .pathParameters['chatId']!;
    expect(
      await tester.runAsync(() => requireSuccess(history.get(id))),
      isNotNull,
    );

    router.pop();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Open chats'), findsOneWidget);
    expect(
      await tester.runAsync(() => requireSuccess(history.list())),
      isEmpty,
    );
  });

  testWidgets('lists conversations and confirms deletion on Android', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final history = ChatHistoryRepository(
      openDatabase: () => databaseFactoryMemory.openDatabase('history-widget'),
    );
    final chat = await tester.runAsync(() async {
      final created = await requireSuccess(history.create());
      await history.saveMessages(created.id, [
        toChatMessage(LlmChatMessage(LlmRole.user, 'Interview prep')),
      ]);
      return created;
    });
    expect(chat, isNotNull);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => _historyScreen(history)),
        GoRoute(
          path: '/chat/free/:chatId',
          builder: (_, _) => const Scaffold(body: Text('Conversation')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: devmateTheme(),
        routerConfig: router,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Interview prep'), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await tester.tap(find.text('Interview prep'));
    await tester.pumpAndSettle();
    expect(find.text('Conversation'), findsOneWidget);
    router.pop();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete conversation'));
    await tester.pumpAndSettle();
    expect(
      await tester.runAsync(() => requireSuccess(history.list())),
      hasLength(1),
    );
    await tester.tap(find.text('Delete conversation').last);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(
      await tester.runAsync(() => requireSuccess(history.list())),
      isEmpty,
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(find.textContaining('No conversations yet'), findsOneWidget);
  });

  testWidgets(
    'desktop tiles clip hover ink and keep vertical spacing between cards',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final history = ChatHistoryRepository(
        openDatabase: () =>
            databaseFactoryMemory.openDatabase('history-desktop-widget'),
      );
      await tester.runAsync(() async {
        final chat = await requireSuccess(history.create());
        await history.saveMessages(chat.id, [
          toChatMessage(LlmChatMessage(LlmRole.user, 'Interview prep')),
        ]);
      });
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => _historyScreen(history)),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          theme: devmateTheme(),
          routerConfig: router,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      final card = tester.widget<Card>(find.byType(Card));
      // Hover/press ink stays inside the rounded card shape.
      expect(card.clipBehavior, Clip.antiAlias);
      // The shared card theme zeroes the Card margin; the list keeps its
      // own tile spacing so cards do not touch.
      expect(card.margin, const EdgeInsets.symmetric(vertical: 4));
      expect(find.text('Interview prep'), findsOneWidget);
    },
  );

  testWidgets(
    'iOS uses a compose action and swipe-to-delete without a trailing trash button',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final history = ChatHistoryRepository(
        openDatabase: () =>
            databaseFactoryMemory.openDatabase('history-ios-widget'),
      );
      await tester.runAsync(() async {
        final chat = await requireSuccess(history.create());
        await history.saveMessages(chat.id, [
          toChatMessage(LlmChatMessage(LlmRole.user, 'Interview prep')),
        ]);
      });
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => _historyScreen(history)),
          GoRoute(
            path: '/chat/free/:chatId',
            builder: (_, _) => const Scaffold(body: Text('Conversation')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(
          theme: devmateTheme(),
          routerConfig: router,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byTooltip('New chat'), findsOneWidget);
      expect(find.byTooltip('Delete conversation'), findsNothing);
      expect(find.text('Interview prep'), findsOneWidget);

      await tester.drag(find.text('Interview prep'), const Offset(-550, 0));
      await tester.pumpAndSettle();
      expect(find.text('Delete conversation'), findsWidgets);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(
        await tester.runAsync(() => requireSuccess(history.list())),
        hasLength(1),
      );

      await tester.drag(find.text('Interview prep'), const Offset(-550, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete conversation').last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(
        await tester.runAsync(() => requireSuccess(history.list())),
        isEmpty,
      );
    },
  );

  testWidgets('a failed creation shows a write error and stays on history', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider(
            create: (_) => ChatHistoryCubit(_FailingCreateHistory())..load(),
            child: const ChatHistoryScreen(),
          ),
        ),
        GoRoute(
          path: '/chat/free/:chatId',
          builder: (_, _) => const Scaffold(body: Text('Conversation')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        theme: devmateTheme(),
        routerConfig: router,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    // The empty history auto-creates a conversation, which fails typed.
    await tester.pumpAndSettle();
    expect(find.text('Could not update chat history'), findsOneWidget);
    expect(find.text('Conversation'), findsNothing);
  });
}

class _FailingCreateHistory implements ChatHistoryAccess {
  @override
  Future<Result<List<ChatSummary>>> list() async => const Result.success([]);

  @override
  Future<Result<ChatSummary>> create() async =>
      const Result.failure(StorageFailure.write());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
