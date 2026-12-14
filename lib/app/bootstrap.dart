import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/platform/app_environment.dart';
import '../data/chat_history_repository.dart';
import '../data/llm_settings.dart';
import '../data/progress_repository.dart';
import '../features/catalog/data/datasources/question_catalog.dart';
import '../features/catalog/data/datasources/user_topics_local_datasource.dart';
import '../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../features/catalog/presentation/cubit/catalog_cubit.dart';
import '../features/settings/domain/repositories/preferences_repository.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/preferences_locale.dart';
import '../ui/training_view_model.dart';
import 'app.dart';
import 'di/injection.dart';

/// Application composition root.
///
/// Creates every application-scoped dependency exactly once and hands them
/// to [DevmateApp] through constructors:
///
/// - Application-scoped, owned by the container/this function for the whole
///   app run and never recreated by theme or locale rebuilds: the platform
///   environment ([AppEnvironment], registered in the DI container),
///   preferences (registered in the DI container), the [SettingsCubit], AI
///   settings, the catalog repository and its [CatalogCubit], the training
///   ViewModel (a legacy dependency until its Cubit migration), and chat
///   history. Screens and route builders must never dispose these shared
///   instances.
/// - Screen-scoped: ViewModels and text/scroll controllers created inside a
///   screen's state are owned by that state and disposed with it.
///
/// The loading order is preserved from the previous `main()`: preferences
/// are read first (language, then AI availability, then theme) by the
/// settings cubit, the saved language selects the catalog language, the
/// catalog is loaded, and only then does training progress loading start.
Future<DevmateApp> bootstrap() async {
  await configureDependencies();
  final environment = getIt<AppEnvironment>();

  final llmSettings = LlmSettingsRepository();
  final preferences = getIt<PreferencesRepository>();
  final settings = SettingsCubit(preferences);
  await settings.load();
  final catalogLanguage =
      settings.state.language.locale?.languageCode ??
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final catalog = CatalogRepositoryImpl(
    userTopicsRepository: getIt<LocalUserTopicsDataSource>(),
    baseTopics: questionCatalogFor(catalogLanguage),
  );
  // Application-scoped observability for the catalog snapshot; registered
  // so the container exposes the same lifetime contract as the other
  // shared dependencies.
  final catalogCubit = CatalogCubit(catalog);
  getIt.registerSingleton<CatalogCubit>(catalogCubit);

  await catalogCubit.load();

  // Legacy ViewModel retained until the training feature migrates to a
  // Cubit; loading starts immediately as before.
  final viewModel = TrainingViewModel(
    LocalProgressRepository(SharedPreferencesAsync()),
    catalogRepository: catalog,
  );
  unawaited(viewModel.load());

  getIt.registerSingleton<SettingsCubit>(settings);

  return DevmateApp(
    environment: environment,
    viewModel: viewModel,
    llmSettings: llmSettings,
    catalog: catalogCubit,
    settings: settings,
    chatHistory: ChatHistoryRepository(),
  );
}
