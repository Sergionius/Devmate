import 'dart:async';

import 'package:devmate/app/router.dart';
import 'package:devmate/core/design_system/design_system.dart';
import 'package:devmate/data/chat_history_repository.dart';
import 'package:devmate/data/llm_chat_provider.dart';
import 'package:devmate/data/llm_settings.dart';
import 'package:devmate/data/progress_repository.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:devmate/ui/training_view_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

import '../support/memory_secure_storage.dart';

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
      final model = TrainingViewModel(
        _MemoryProgressRepository(),
        catalogRepository: catalog,
      );

      unawaited(model.load());
      final history = ChatHistoryRepository(
        openDatabase: () =>
            databaseFactoryMemory.openDatabase('swipe-back-test'),
      );
      await tester.runAsync(() async {
        final chat = await history.create();
        await history.saveMessages(chat.id, [
          LlmChatMessage(LlmRole.user, 'Existing conversation'),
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

class _MemoryProgressRepository implements ProgressRepository {
  Map<String, int> scores = {};

  @override
  Future<Map<String, int>> load() async => {...scores};

  @override
  Future<void> save(Map<String, int> scores) async {
    this.scores = {...scores};
  }
}
