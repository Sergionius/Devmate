import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/platform/app_environment.dart';
import '../features/ai_settings/domain/repositories/ai_settings_repository.dart';
import '../features/ai_settings/domain/repositories/connection_tester.dart';
import '../features/backup/domain/repositories/backup_codec.dart';
import '../features/catalog/data/datasources/question_catalog.dart';
import '../features/catalog/data/datasources/user_topics_local_datasource.dart';
import '../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../features/catalog/presentation/cubit/catalog_cubit.dart';
import '../features/chat/domain/repositories/chat_reply_parser.dart';
import '../features/chat/domain/repositories/chat_session_factory.dart';
import '../features/chat_history/data/repositories/chat_history_repository.dart';
import '../features/settings/domain/repositories/preferences_repository.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/preferences_locale.dart';
import '../features/training/data/datasources/progress_local_datasource.dart';
import '../features/training/data/repositories/progress_repository_impl.dart';
import '../features/training/domain/repositories/progress_repository.dart';
import '../features/training/presentation/cubit/training_cubit.dart';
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
///   settings, the catalog repository and its [CatalogCubit], the progress
///   repository and its [TrainingCubit], and chat history. Screens and
///   route builders must never dispose these shared instances.
/// - Screen-scoped: Cubits and text/scroll controllers created inside a
///   screen's state are owned by that state and disposed with it.
///
/// The loading order is preserved from the previous `main()`: preferences
/// are read first (language, then AI availability, then theme) by the
/// settings cubit, the saved language selects the catalog language, the
/// catalog is loaded, and only then does training progress loading start.
Future<DevmateApp> bootstrap() async {
  await configureDependencies();
  final environment = getIt<AppEnvironment>();

  final llmSettings = getIt<AiSettingsRepository>();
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

  // Shares the loaded catalog so progress only tracks questions that still
  // exist; the datasource comes from the DI container.
  final progressRepository = ProgressRepositoryImpl(
    localDatasource: getIt<LocalProgressDatasource>(),
    catalogRepository: catalog,
  );
  final training = TrainingCubit(progressRepository);
  getIt.registerSingleton<ProgressRepository>(progressRepository);
  getIt.registerSingleton<TrainingCubit>(training);

  await catalogCubit.load();

  // Progress loading starts after the catalog is loaded, as before.
  unawaited(training.load());

  getIt.registerSingleton<SettingsCubit>(settings);

  return DevmateApp(
    environment: environment,
    training: training,
    llmSettings: llmSettings,
    catalog: catalogCubit,
    settings: settings,
    chatHistory: ChatHistoryRepository(),
    connectionTester: getIt<ConnectionTester>(),
    backupCodec: getIt<BackupCodec>(),
    replyParser: getIt<ChatReplyParser>(),
    sessionFactory: getIt<ChatSessionFactory>(),
  );
}
