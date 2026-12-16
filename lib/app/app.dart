import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/platform/app_environment.dart';
import '../features/ai_settings/domain/repositories/ai_settings_repository.dart';
import '../features/ai_settings/domain/repositories/connection_tester.dart';
import '../features/ai_settings/presentation/cubit/ai_settings_cubit.dart';
import '../features/backup/data/repositories/backup_codec_impl.dart';
import '../features/backup/domain/repositories/backup_codec.dart';
import '../features/backup/domain/repositories/backup_repository.dart';
import '../features/backup/presentation/cubit/backup_cubit.dart';
import '../features/catalog/data/repositories/catalog_codec_impl.dart';
import '../features/catalog/domain/entities/interview_topic.dart';
import '../features/catalog/domain/repositories/catalog_codec.dart';
import '../features/catalog/domain/repositories/catalog_repository.dart';
import '../features/catalog/presentation/cubit/edit_topic_cubit.dart';
import '../features/chat/data/repositories/chat_reply_parser_impl.dart';
import '../features/chat/data/repositories/chat_session_factory_impl.dart';
import '../features/chat/data/repositories/connection_tester_impl.dart';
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
import '../features/settings/presentation/cubit/settings_state.dart';
import '../features/settings/presentation/preferences_locale.dart';
import '../features/training/domain/repositories/progress_repository.dart';
import '../features/training/presentation/cubit/topic_cubit.dart';
import '../features/vacancy/presentation/cubit/vacancy_cubit.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';

/// Root application widget.
///
/// Owns the single [GoRouter] instance: the router is created once in the
/// constructor and reused across every theme and locale rebuild below, so
/// navigation state and deep links survive preference changes. The
/// application-scoped [SettingsCubit] drives the interface language and
/// theme through [BlocBuilder]; the Telegram host theme keeps precedence
/// over the saved preference. Dependencies are injected by the composition
/// root ([bootstrap]); widget tests construct the app directly with their
/// own instances. The host environment is attached to the router here
/// exactly once.
class DevmateApp extends StatelessWidget {
  DevmateApp({
    super.key,
    required ProgressRepository progressRepository,

    required AiSettingsRepository llmSettings,
    required CatalogRepository catalog,
    SettingsCubit? settings,
    this.locale,
    this.chatHistory,
    this.backupRepository,
    this.preferences,
    this.environment,
    ConnectionTester connectionTester = const ConnectionTesterImpl(),
    BackupCodec backupCodec = const BackupCodecImpl(
      catalogCodec: CatalogCodecImpl(),
    ),
    CatalogCodec catalogCodec = const CatalogCodecImpl(),
    ChatReplyParser replyParser = const ChatReplyParserImpl(),
    ChatSessionFactory sessionFactory = const ChatSessionFactoryImpl(),
    EditTopicCubit Function(String topicId)? editTopicCubitFactory,
    HomeCubit Function()? homeCubitFactory,
    TopicCubit Function(String topicId)? topicCubitFactory,
    PracticeCubit Function(InterviewTopic topic, int initialIndex)?
    practiceCubitFactory,
    SearchCubit Function()? searchCubitFactory,
    VacancyCubit Function()? vacancyCubitFactory,
    AiSettingsCubit Function()? aiSettingsCubitFactory,
    BackupCubit Function()? backupCubitFactory,
    ChatHistoryCubit Function()? chatHistoryCubitFactory,
    ChatCubit Function(ChatCubitParameters parameters)? chatCubitFactory,
  }) : _settings = settings,
       router = createRouter(
         progressRepository,
         llmSettings,
         catalog,
         settings: settings,
         chatHistory: chatHistory,
         connectionTester: connectionTester,
         backupCodec: backupCodec,
         catalogCodec: catalogCodec,
         backupRepository: backupRepository,
         preferences: preferences,
         replyParser: replyParser,
         sessionFactory: sessionFactory,
         editTopicCubitFactory: editTopicCubitFactory,
         homeCubitFactory: homeCubitFactory,
         topicCubitFactory: topicCubitFactory,
         practiceCubitFactory: practiceCubitFactory,
         searchCubitFactory: searchCubitFactory,
         vacancyCubitFactory: vacancyCubitFactory,
         aiSettingsCubitFactory: aiSettingsCubitFactory,
         backupCubitFactory: backupCubitFactory,
         chatHistoryCubitFactory: chatHistoryCubitFactory,
         chatCubitFactory: chatCubitFactory,
       ),
       _progress = progressRepository {
    environment?.attachRouter(router);
  }

  final GoRouter router;
  final AppEnvironment? environment;
  final Locale? locale;
  final ProgressReader _progress;

  /// Application-scoped settings; `null` keeps the defaults (dark theme,
  /// system language) for tests that do not exercise preferences.
  final SettingsCubit? _settings;

  final ChatHistoryRepository? chatHistory;
  final BackupRepository? backupRepository;
  final PreferencesRepository? preferences;

  @override
  Widget build(BuildContext context) {
    final hostTheme = environment?.preferredTheme;
    final app = hostTheme == null
        ? _buildApp(null)
        : ValueListenableBuilder<ThemeMode?>(
            valueListenable: hostTheme,
            builder: (context, mode, _) => _buildApp(mode),
          );
    return RepositoryProvider<ProgressReader>.value(
      value: _progress,
      child: _settings == null
          ? app
          : BlocProvider<SettingsCubit>.value(value: _settings, child: app),
    );
  }

  Widget _buildApp(ThemeMode? hostMode) {
    final settingsCubit = _settings;
    Widget app = _materialApp(
      locale,
      effectiveThemeMode(
        settingsCubit?.state.theme.mode ?? ThemeMode.dark,
        hostMode,
      ),
    );
    if (settingsCubit != null) {
      app = BlocBuilder<SettingsCubit, SettingsState>(
        bloc: settingsCubit,
        builder: (context, state) => _materialApp(
          state.language.locale ?? locale,
          effectiveThemeMode(state.theme.mode, hostMode),
        ),
      );
    }
    return app;
  }

  Widget _materialApp(Locale? localeOverride, ThemeMode mode) =>
      MaterialApp.router(
        title: 'Devmate',
        debugShowCheckedModeBanner: false,
        locale: localeOverride,
        theme: devmateLightTheme(),
        darkTheme: devmateTheme(),
        themeMode: mode,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      );
}
