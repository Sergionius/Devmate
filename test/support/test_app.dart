import 'package:devmate/app/app.dart';
import 'package:devmate/app/router.dart';
import 'package:devmate/core/platform/app_environment.dart';
import 'package:devmate/features/ai_settings/domain/repositories/ai_settings_repository.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'test_dependencies.dart';

/// Owns the isolated dependency container, router, and app used in widget tests.
class TestAppHarness {
  const TestAppHarness({required this.dependencies, required this.app});

  final GetIt dependencies;
  final DevmateApp app;

  /// Disposes the router and all resources owned by the test container.
  Future<void> dispose() async {
    app.router.dispose();
    await disposeTestDependencies(dependencies);
  }
}

/// Builds an app using explicit test dependencies and no production fallbacks.
Future<TestAppHarness> createTestApp({
  required CatalogRepository catalog,
  ProgressRepository? progressRepository,
  AiSettingsRepository? aiSettingsRepository,
  ChatHistoryRepository? chatHistoryRepository,
  PreferencesRepository? preferencesRepository,
  SettingsCubit? settingsCubit,
  Locale? locale,
}) async {
  final dependencies = await createTestDependencies(
    catalog: catalog,
    progressRepository: progressRepository,
    aiSettingsRepository: aiSettingsRepository,
    chatHistoryRepository: chatHistoryRepository,
    preferencesRepository: preferencesRepository,
    settingsCubit: settingsCubit,
  );
  final environment = dependencies<AppEnvironment>();
  final router = createRouter(dependencies);
  environment.attachRouter(router);
  final app = DevmateApp(
    router: router,
    environment: environment,
    settings: dependencies<SettingsCubit>(),
    progress: dependencies<ProgressReader>(),
    locale: locale,
  );
  return TestAppHarness(dependencies: dependencies, app: app);
}
