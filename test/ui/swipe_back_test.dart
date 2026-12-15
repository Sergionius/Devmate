import 'dart:async';

import 'package:devmate/app/router.dart';
import 'package:devmate/core/design_system/design_system.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/mappers/chat_message_mapper.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/training/presentation/cubit/training_cubit.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

import '../support/fake_progress_repository.dart';
import '../support/memory_secure_storage.dart';
import '../support/result_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final storage = MemorySecureStorage()
    ..values['llm.baseUrl'] = 'https://example.com/v1'
    ..values['llm.model'] = 'test-model'
    ..values['llm.apiKey'] = 'test-key';

  testWidgets('edge swipe from the left pops the pushed route on iOS', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      final catalog = CatalogRepositoryImpl();
      final model = TrainingCubit(FakeProgressRepository());

      unawaited(model.load());
      final history = ChatHistoryRepository(
        openDatabase: () =>
            databaseFactoryMemory.openDatabase('swipe-back-test'),
      );
      await tester.runAsync(() async {
        final chat = await requireSuccess(history.create());
        await history.saveMessages(chat.id, [
          toChatMessage(LlmChatMessage(LlmRole.user, 'Existing conversation')),
        ]);
      });
      final router = createRouter(
        model,
        LlmSettingsRepository(storage: storage),
        CatalogCubit(catalog),
        chatHistory: history,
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
      await tester.pumpAndSettle();

      unawaited(router.push('/chat/free'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      const action = 'New chat';
      expect(find.byTooltip(action), findsOneWidget);

      final gesture = await tester.startGesture(const Offset(2, 300));
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(650, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.byTooltip(action), findsNothing);
      expect(router.routeInformationProvider.value.uri.path, '/');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
