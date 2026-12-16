import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/platform/app_environment.dart';
import '../features/catalog/data/datasources/question_catalog.dart';
import '../features/catalog/data/datasources/user_topics_local_datasource.dart';
import '../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../features/catalog/domain/repositories/catalog_repository.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/preferences_locale.dart';
import '../features/training/data/datasources/progress_local_datasource.dart';
import '../features/training/data/repositories/progress_repository_impl.dart';
import '../features/training/domain/repositories/progress_repository.dart';
import 'app.dart';
import 'di/injection.dart';
import 'router.dart';

/// Initializes application dependencies and creates the app's single router.
///
/// Preferences are loaded before selecting the catalog language. The catalog
/// is loaded before progress so restored scores can be normalized against its
/// question IDs. Runtime-selected catalog and progress repositories are
/// registered here; generated dependencies remain container-owned.
Future<DevmateApp> bootstrap() async {
  await configureDependencies();
  final environment = getIt<AppEnvironment>();
  final settings = getIt<SettingsCubit>();
  await settings.load();

  final catalogLanguage =
      settings.state.language.locale?.languageCode ??
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final catalog = CatalogRepositoryImpl(
    userTopicsRepository: getIt<UserTopicsDataSource>(),
    baseTopics: questionCatalogFor(catalogLanguage),
  );
  getIt.registerSingleton<CatalogRepository>(
    catalog,
    dispose: (_) => catalog.dispose(),
  );

  final progress = ProgressRepositoryImpl(
    localDatasource: getIt<ProgressLocalDatasource>(),
    catalogRepository: catalog,
  );
  getIt.registerSingleton<ProgressRepository>(
    progress,
    dispose: (_) => progress.dispose(),
  );

  await catalog.load();
  unawaited(progress.load());

  final router = createRouter(getIt);
  environment.attachRouter(router);
  return DevmateApp(
    router: router,
    environment: environment,
    settings: settings,
    progress: getIt<ProgressReader>(),
  );
}
