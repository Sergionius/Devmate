import 'package:devmate/app/di/injection.dart';
import 'package:devmate/app/router.dart';
import 'package:devmate/app/startup/startup_cubit.dart';
import 'package:devmate/core/platform/app_environment.dart';
import 'package:devmate/features/ai_settings/domain/repositories/ai_settings_repository.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:devmate/features/training/data/datasources/progress_local_datasource.dart';
import 'package:devmate/features/training/data/repositories/progress_repository_impl.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'memory_secure_storage.dart';

/// Creates an isolated, platform-safe container for application tests.
///
/// Generated application-owned dependencies are configured in the test
/// environment. Runtime-selected catalog/progress instances and platform
/// services are explicit test registrations, never production defaults.
Future<GetIt> createTestDependencies({
  required CatalogRepository catalog,
  ProgressRepository? progressRepository,
  AiSettingsRepository? aiSettingsRepository,
  ChatHistoryRepository? chatHistoryRepository,
  PreferencesRepository? preferencesRepository,
  SettingsCubit? settingsCubit,
}) async {
  SharedPreferences.setMockInitialValues({});
  final container = GetIt.asNewInstance();
  await configureDependencies(
    container: container,
    environment: Environment.test,
  );
  container.registerSingleton<AppEnvironment>(
    BrowserEnvironment(),
    dispose: (environment) => environment.dispose(),
  );
  container.registerSingleton<FlutterSecureStorage>(MemorySecureStorage());
  container.registerSingleton<ChatHistoryRepository>(
    chatHistoryRepository ??
        ChatHistoryRepository(
          openDatabase: () => databaseFactoryMemory.openDatabase(
            'test-chat-history-${identityHashCode(container)}',
          ),
        ),
    dispose: (repository) => repository.close(),
  );
  container.registerSingleton<CatalogRepository>(
    catalog,
    dispose: (repository) async {
      if (repository is CatalogRepositoryImpl) await repository.dispose();
    },
  );
  final progress =
      progressRepository ??
      ProgressRepositoryImpl(
        localDatasource: container<ProgressLocalDatasource>(),
        catalogRepository: catalog,
      );
  container.registerSingleton<ProgressRepository>(
    progress,
    dispose: (_) async {
      if (progress is ProgressRepositoryImpl) await progress.dispose();
    },
  );
  // Composition parity with bootstrap: the startup cubit is owned by the
  // container, so a reset closes it and disposes the router it created.
  final startup = StartupCubit(
    catalog: catalog,
    progress: progress,
    environment: container<AppEnvironment>(),
    createRouter: () => createRouter(container),
  );
  container.registerSingleton<StartupCubit>(
    startup,
    dispose: (cubit) => cubit.close(),
  );
  if (aiSettingsRepository != null) {
    await container.unregister<AiSettingsRepository>();
    container.registerSingleton<AiSettingsRepository>(aiSettingsRepository);
  }
  if (preferencesRepository != null) {
    await container.unregister<PreferencesRepository>();
    container.registerSingleton<PreferencesRepository>(preferencesRepository);
  }
  if (settingsCubit != null) {
    await container.unregister<SettingsCubit>();
    container.registerSingleton<SettingsCubit>(
      settingsCubit,
      dispose: (cubit) => cubit.close(),
    );
  }
  return container;
}

/// Resets a test container and disposes resources it owns.
Future<void> disposeTestDependencies(GetIt container) => container.reset();
