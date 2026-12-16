import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/platform/app_environment.dart';
import '../features/ai_settings/domain/repositories/ai_settings_repository.dart';
import '../features/ai_settings/domain/repositories/connection_tester.dart';
import '../features/ai_settings/presentation/cubit/ai_settings_cubit.dart';
import '../features/backup/domain/repositories/backup_codec.dart';
import '../features/backup/domain/repositories/backup_repository.dart';
import '../features/backup/presentation/cubit/backup_cubit.dart';
import '../features/catalog/data/datasources/question_catalog.dart';
import '../features/catalog/data/datasources/user_topics_local_datasource.dart';
import '../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../features/catalog/domain/repositories/catalog_repository.dart';
import '../features/catalog/presentation/cubit/edit_topic_cubit.dart';
import '../features/chat/domain/repositories/chat_reply_parser.dart';
import '../features/chat/domain/repositories/chat_session_factory.dart';
import '../features/chat/presentation/cubit/chat_cubit.dart';
import '../features/chat_history/data/repositories/chat_history_repository.dart';
import '../features/chat_history/presentation/cubit/chat_history_cubit.dart';
import '../features/home/presentation/cubit/home_cubit.dart';
import '../features/practice/presentation/cubit/practice_cubit.dart';
import '../features/search/presentation/cubit/search_cubit.dart';
import '../features/settings/domain/repositories/preferences_repository.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/preferences_locale.dart';
import '../features/training/data/datasources/progress_local_datasource.dart';
import '../features/training/data/repositories/progress_repository_impl.dart';
import '../features/training/domain/repositories/progress_repository.dart';
import '../features/training/presentation/cubit/topic_cubit.dart';
import '../features/vacancy/presentation/cubit/vacancy_cubit.dart';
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
///   settings, the catalog repository, the progress repository, and chat
///   history. Screens and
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
  final settings = getIt<SettingsCubit>();
  await settings.load();
  final catalogLanguage =
      settings.state.language.locale?.languageCode ??
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final catalog = CatalogRepositoryImpl(
    userTopicsRepository: getIt<UserTopicsDataSource>(),
    baseTopics: questionCatalogFor(catalogLanguage),
  );
  // Built-in topics depend on saved runtime language, so this repository is
  // created and registered here before contextual progress is constructed.
  getIt.registerSingleton<CatalogRepository>(
    catalog,
    dispose: (_) => catalog.dispose(),
  );
  // Shares the loaded catalog so progress only tracks questions that still
  // exist; the datasource comes from the DI container.
  final progressRepository = ProgressRepositoryImpl(
    localDatasource: getIt<ProgressLocalDatasource>(),
    catalogRepository: catalog,
  );
  // Progress normalization depends on the runtime-selected catalog instance.
  getIt.registerSingleton<ProgressRepository>(
    progressRepository,
    dispose: (_) => progressRepository.dispose(),
  );
  await catalog.load();

  // Progress loading starts only after the catalog is available for
  // normalization, as before.
  unawaited(progressRepository.load());

  return DevmateApp(
    environment: environment,
    progressRepository: progressRepository,
    llmSettings: llmSettings,
    catalog: catalog,
    settings: settings,
    chatHistory: getIt<ChatHistoryRepository>(),
    backupRepository: getIt<BackupRepository>(),
    preferences: preferences,
    connectionTester: getIt<ConnectionTester>(),
    backupCodec: getIt<BackupCodec>(),
    replyParser: getIt<ChatReplyParser>(),
    sessionFactory: getIt<ChatSessionFactory>(),
    editTopicCubitFactory: (topicId) => getIt<EditTopicCubit>(param1: topicId),
    homeCubitFactory: getIt.call<HomeCubit>,
    topicCubitFactory: (topicId) => getIt<TopicCubit>(param1: topicId),
    practiceCubitFactory: (topic, index) =>
        getIt<PracticeCubit>(param1: topic, param2: index),
    searchCubitFactory: getIt.call<SearchCubit>,
    vacancyCubitFactory: getIt.call<VacancyCubit>,
    aiSettingsCubitFactory: getIt.call<AiSettingsCubit>,
    backupCubitFactory: getIt.call<BackupCubit>,
    chatHistoryCubitFactory: getIt.call<ChatHistoryCubit>,
    chatCubitFactory: (parameters) => getIt<ChatCubit>(param1: parameters),
  );
}
