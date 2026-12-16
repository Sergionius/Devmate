import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../features/ai_settings/domain/repositories/ai_settings_repository.dart';
import '../features/ai_settings/domain/repositories/connection_tester.dart';
import '../features/ai_settings/presentation/cubit/ai_settings_cubit.dart';
import '../features/ai_settings/presentation/screens/ai_settings_screen.dart';
import '../features/backup/data/datasources/transfer_defaults.dart';
import '../features/backup/data/repositories/backup_codec_impl.dart';
import '../features/backup/domain/repositories/backup_codec.dart';
import '../features/backup/domain/repositories/backup_repository.dart';
import '../features/backup/domain/usecases/backup_coordinator.dart';
import '../features/backup/presentation/cubit/backup_cubit.dart';
import '../features/backup/presentation/screens/data_settings_screen.dart';
import '../features/catalog/data/repositories/catalog_codec_impl.dart';
import '../features/catalog/domain/entities/interview_topic.dart';
import '../features/catalog/domain/repositories/catalog_codec.dart';
import '../features/catalog/domain/repositories/catalog_repository.dart';
import '../features/catalog/presentation/cubit/edit_topic_cubit.dart';
import '../features/catalog/presentation/screens/edit_topic_screen.dart';
import '../features/chat/data/repositories/chat_reply_parser_impl.dart';
import '../features/chat/data/repositories/chat_session_factory_impl.dart';
import '../features/chat/data/repositories/connection_tester_impl.dart';
import '../features/chat/domain/entities/chat_context.dart';
import '../features/chat/domain/repositories/chat_reply_parser.dart';
import '../features/chat/domain/repositories/chat_session_factory.dart';
import '../features/chat/presentation/cubit/chat_cubit.dart';
import '../features/chat/presentation/screens/chat_screen.dart';
import '../features/chat_history/data/repositories/chat_history_repository.dart';
import '../features/chat_history/presentation/cubit/chat_history_cubit.dart';
import '../features/chat_history/presentation/screens/chat_history_screen.dart';
import '../features/home/presentation/cubit/home_cubit.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/practice/presentation/cubit/practice_cubit.dart';
import '../features/practice/presentation/screens/practice_screen.dart';
import '../features/search/presentation/cubit/search_cubit.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/settings/data/datasources/preferences_local_datasource.dart';
import '../features/settings/data/repositories/preferences_repository_impl.dart';
import '../features/settings/domain/repositories/preferences_repository.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/cubit/settings_state.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/training/domain/repositories/progress_repository.dart';
import '../features/training/presentation/cubit/topic_cubit.dart';
import '../features/training/presentation/screens/topic_screen.dart';
import '../features/vacancy/domain/usecases/generate_vacancy_questions.dart';
import '../features/vacancy/presentation/cubit/vacancy_cubit.dart';
import '../features/vacancy/presentation/screens/vacancy_screen.dart';
import '../l10n/l10n.dart';

/// Rebuilds [builder] whenever the settings cubit flips AI availability,
/// replacing the previous global `aiDisabled` ValueNotifier.
Widget _aiAware(
  SettingsCubit settings,
  Widget Function(bool aiDisabled) builder,
) => BlocSelector<SettingsCubit, SettingsState, bool>(
  bloc: settings,
  selector: (state) => state.aiDisabled,
  builder: (context, aiDisabled) => builder(aiDisabled),
);

CustomTransitionPage<Object?> _transitionPage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  final theme = Theme.of(context);
  final duration =
      theme.pageTransitionsTheme.builders[theme.platform]?.transitionDuration ??
      const Duration(milliseconds: 300);
  return CustomTransitionPage<Object?>(
    key: state.pageKey,
    name: state.name ?? state.path,
    arguments: <String, String>{
      ...state.pathParameters,
      ...state.uri.queryParameters,
    },
    restorationId: state.pageKey.value,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        Theme.of(context).pageTransitionsTheme.buildTransitions(
          ModalRoute.of(context)! as PageRoute,
          context,
          animation,
          secondaryAnimation,
          child,
        ),
  );
}

GoRoute _route({
  required String path,
  required GoRouterWidgetBuilder builder,
  List<GoRoute> routes = const [],
}) => GoRoute(
  path: path,
  pageBuilder: (context, state) =>
      _transitionPage(context, state, builder(context, state)),
  routes: routes,
);

GoRouter createRouter(
  ProgressRepository progressRepository,
  AiSettingsRepository llmSettings,
  CatalogRepository catalog, {
  SettingsCubit? settings,
  ChatHistoryRepository? chatHistory,
  ConnectionTester connectionTester = const ConnectionTesterImpl(),
  BackupCodec backupCodec = const BackupCodecImpl(
    catalogCodec: CatalogCodecImpl(),
  ),
  CatalogCodec catalogCodec = const CatalogCodecImpl(),
  BackupRepository? backupRepository,
  PreferencesRepository? preferences,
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
}) {
  chatHistory ??= ChatHistoryRepository();
  if (settings != null &&
      (preferences == null || !settings.isBoundTo(preferences))) {
    throw ArgumentError(
      'Pass the PreferencesRepository shared with settings to the router.',
    );
  }
  // Standalone router tests may omit app-scoped settings; production passes
  // the cubit and its repository from bootstrap. Keep a final local for the
  // route closures and the fallback backup coordinator.
  final preferencesRepository =
      preferences ??
      (settings == null
          ? PreferencesRepositoryImpl(PreferencesLocalDatasource())
          : null);
  final SettingsCubit settingsCubit =
      settings ?? SettingsCubit(preferencesRepository!);
  final sharedProgress = progressRepository;
  final createEditTopicCubit =
      editTopicCubitFactory ??
      (topicId) => EditTopicCubit(catalog, catalog, topicId);
  final createHomeCubit =
      homeCubitFactory ?? () => HomeCubit(catalog, catalog, sharedProgress);
  final createTopicCubit =
      topicCubitFactory ??
      (topicId) => TopicCubit(catalog, sharedProgress, sharedProgress, topicId);
  final createSearchCubit = searchCubitFactory ?? () => SearchCubit(catalog);
  final createVacancyCubit =
      vacancyCubitFactory ??
      () => VacancyCubit(
        settings: llmSettings,
        catalog: catalog,
        catalogEditor: catalog,
        sessionFactory: sessionFactory,
        generateQuestions: GenerateVacancyQuestions(replyParser),
      );
  final createPracticeCubit =
      practiceCubitFactory ??
      (topic, index) => PracticeCubit(topic, index, sharedProgress);
  final backupRepo =
      backupRepository ??
      BackupCoordinator(
        codec: backupCodec,
        catalogCodec: catalogCodec,
        aiSettings: llmSettings,
        catalog: catalog,
        progress: sharedProgress,
        preferences: preferencesRepository,
        chatHistory: chatHistory,
      );
  final createAiSettingsCubit =
      aiSettingsCubitFactory ??
      () => AiSettingsCubit(llmSettings, connectionTester);
  final createBackupCubit = backupCubitFactory ?? () => BackupCubit(backupRepo);
  final createChatHistoryCubit =
      chatHistoryCubitFactory ?? () => ChatHistoryCubit(chatHistory!);
  final createChatCubit =
      chatCubitFactory ??
      (parameters) => ChatCubit(
        parameters,
        settingsRepository: llmSettings,
        sessionFactory: sessionFactory,
        catalog: catalog,
        catalogEditor: catalog,
        progress: sharedProgress,
        answerRecorder: sharedProgress,
        historyRepository: chatHistory!,
        replyParser: replyParser,
      );
  Widget chatPage(
    BuildContext context, {
    required ChatContext chatContext,
    required String systemPrompt,
    required String title,
    required String intro,
    List<String> suggestions = const [],
    String? initialQuestion,
    String? initialInput,
  }) => BlocProvider(
    create: (_) => createChatCubit(
      ChatCubitParameters(context: chatContext, systemPrompt: systemPrompt),
    )..loadSettings(),
    child: ChatScreen(
      title: title,
      intro: intro,
      suggestions: suggestions,
      initialQuestion: initialQuestion,
      initialInput: initialInput,
    ),
  );
  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    initialLocation: '/',
    errorBuilder: (context, state) => const NotFoundScreen(),
    routes: [
      _route(
        path: '/',
        builder: (context, state) => BlocProvider(
          create: (_) => createHomeCubit()..loadProgress(),
          child: _aiAware(
            settingsCubit,
            (aiDisabled) => HomeScreen(aiDisabled: aiDisabled),
          ),
        ),
      ),
      _route(
        path: '/vacancy',
        builder: (context, state) => _aiAware(
          settingsCubit,
          (aiDisabled) => BlocProvider(
            create: (_) => createVacancyCubit(),
            child: VacancyScreen(aiDisabled: aiDisabled),
          ),
        ),
      ),
      _route(
        path: '/search',
        builder: (context, state) => BlocProvider(
          create: (_) => createSearchCubit(),
          child: const SearchScreen(),
        ),
      ),
      _route(
        path: '/settings',
        builder: (context, state) => BlocProvider.value(
          value: settingsCubit,
          child: const SettingsScreen(),
        ),
        routes: [
          _route(
            path: 'ai',
            builder: (context, state) => BlocProvider(
              create: (_) => createAiSettingsCubit(),
              child: const AiSettingsScreen(),
            ),
          ),
          _route(
            path: 'data',
            builder: (context, state) => BlocProvider(
              create: (_) => createBackupCubit(),
              child: const DataSettingsScreen(
                pickJsonFile: defaultPickJsonFile,
                shareJsonFile: defaultShareJsonFile,
              ),
            ),
          ),
        ],
      ),
      _route(
        path: '/chat/free',
        builder: (context, state) => BlocProvider(
          create: (_) => createChatHistoryCubit(),
          child: const ChatHistoryScreen(),
        ),
        routes: [
          _route(
            path: ':chatId',
            builder: (context, state) => chatPage(
              context,
              title: context.l10n.freeChatTitle,
              chatContext: FreeConversationContext(
                chatId: state.pathParameters['chatId'],
              ),
              systemPrompt: context.l10n.freeSystemPrompt,
              intro: context.l10n.freeChatIntro,
              suggestions: [
                context.l10n.freeSuggestionIcebreaker,
                context.l10n.freeSuggestionCareer,
                context.l10n.freeSuggestionFun,
              ],
            ),
          ),
        ],
      ),
      _route(
        path: '/chat/create/:topicId',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          if (topic == null) return const NotFoundScreen();
          return chatPage(
            context,
            title: context.l10n.appendChatTitle(topic.title),
            chatContext: TopicExtensionContext(topicId: topic.id),
            systemPrompt: context.l10n.appendSystemPrompt(
              topic.title,
              topic.questions.map((q) => '- ${q.prompt}').join('\n'),
            ),
            intro: context.l10n.appendChatIntro,
            suggestions: [
              context.l10n.appendSuggestionBasics(topic.title),
              context.l10n.appendSuggestionPractice(topic.title),
              context.l10n.appendSuggestionEdgeCases,
            ],
          );
        },
      ),
      _route(
        path: '/chat/create',
        builder: (context, state) => chatPage(
          context,
          title: context.l10n.createChatTitle,
          chatContext: const NewTopicCreationContext(),
          systemPrompt: context.l10n.createSystemPrompt,
          intro: context.l10n.createChatIntro,
          suggestions: [
            context.l10n.createSuggestionDocker,
            context.l10n.createSuggestionTypescript,
            context.l10n.createSuggestionSql,
          ],
        ),
      ),
      _route(
        path: '/chat/topic/:topicId',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          if (topic == null) return const NotFoundScreen();
          return chatPage(
            context,
            title: context.l10n.topicChatTitle(topic.title),
            chatContext: const TopicDiscussionContext(),
            systemPrompt: context.l10n.topicSystemPrompt(
              topic.title,
              topic.description,
            ),
            intro: context.l10n.topicChatIntro,
            suggestions: [
              context.l10n.topicSuggestionStart,
              context.l10n.topicSuggestionQuiz,
              context.l10n.topicSuggestionExplainer,
            ],
          );
        },
      ),
      _route(
        path: '/chat/question/:topicId/:index',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          final index = int.tryParse(state.pathParameters['index']!) ?? 0;
          final question =
              (topic == null || index < 0 || index >= topic.questions.length)
              ? null
              : topic.questions[index];
          if (question == null) return const NotFoundScreen();
          final draft = (state.extra is String) ? state.extra as String : '';
          return chatPage(
            context,
            title: context.l10n.questionChatTitle(index + 1),
            chatContext: QuestionDiscussionContext(questionId: question.id),
            systemPrompt:
                context.l10n.questionSystemPrompt(
                  question.prompt,
                  question.answer,
                ) +
                (draft.trim().isNotEmpty
                    ? context.l10n.questionDraftPart(draft.trim())
                    : ''),
            initialQuestion: question.prompt,
            initialInput: draft,
            intro: context.l10n.questionChatIntro,
          );
        },
      ),
      _route(
        path: '/topic/:topicId',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          if (topic == null) return const NotFoundScreen();
          return _aiAware(
            settingsCubit,
            (aiDisabled) => BlocProvider(
              create: (_) => createTopicCubit(topic.id),
              child: TopicScreen(aiDisabled: aiDisabled),
            ),
          );
        },
        routes: [
          _route(
            path: 'edit',
            builder: (context, state) {
              final topic = catalog.topicById(state.pathParameters['topicId']!);
              if (topic == null) return const NotFoundScreen();
              return BlocProvider(
                create: (_) => createEditTopicCubit(topic.id),
                child: const EditTopicScreen(),
              );
            },
          ),
          _route(
            path: 'edit/question/:questionId',
            builder: (context, state) {
              final topic = catalog.topicById(state.pathParameters['topicId']!);
              final questionId = state.pathParameters['questionId']!;
              final question = topic?.questions
                  .where((q) => q.id == questionId)
                  .firstOrNull;
              if (topic == null || question == null) {
                return const NotFoundScreen();
              }
              return chatPage(
                context,
                title: context.l10n.appendChatTitle(topic.title),
                chatContext: QuestionEditingContext(questionId: question.id),
                systemPrompt: context.l10n.questionSystemPrompt(
                  question.prompt,
                  question.answer,
                ),
                intro: context.l10n.questionChatIntro,
                suggestions: [context.l10n.appendSuggestionEdgeCases],
              );
            },
          ),
          _route(
            path: 'practice/:index',
            builder: (context, state) {
              final topic = catalog.topicById(state.pathParameters['topicId']!);
              if (topic == null || topic.questions.isEmpty) {
                return const NotFoundScreen();
              }
              final index = int.tryParse(state.pathParameters['index']!) ?? 0;
              return _aiAware(
                settingsCubit,
                (aiDisabled) => RepositoryProvider<ProgressReader>.value(
                  value: sharedProgress,
                  child: BlocProvider(
                    create: (_) => createPracticeCubit(
                      topic,
                      index.clamp(0, topic.questions.length - 1),
                    ),
                    child: PracticeScreen(aiDisabled: aiDisabled),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    ],
  );
}

class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('devmate')),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Eyebrow('404'),
          const SizedBox(height: 12),
          Text(
            context.l10n.pageNotFound,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => context.go('/'),
            child: Text(context.l10n.goHome),
          ),
        ],
      ),
    ),
  );
}
