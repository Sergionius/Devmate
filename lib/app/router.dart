import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../features/ai_settings/presentation/cubit/ai_settings_cubit.dart';
import '../features/ai_settings/presentation/screens/ai_settings_screen.dart';
import '../features/backup/presentation/cubit/backup_cubit.dart';
import '../features/backup/presentation/screens/data_settings_screen.dart';
import '../features/catalog/domain/repositories/catalog_reader.dart';
import '../features/catalog/presentation/cubit/edit_topic_cubit.dart';
import '../features/catalog/presentation/screens/edit_topic_screen.dart';
import '../features/chat/presentation/chat_route_content.dart';
import '../features/chat/presentation/cubit/chat_cubit.dart';
import '../features/chat_history/presentation/cubit/chat_history_cubit.dart';
import '../features/chat_history/presentation/screens/chat_history_screen.dart';
import '../features/home/presentation/cubit/home_cubit.dart';
import '../features/home/presentation/screens/home_screen.dart';
import '../features/practice/presentation/cubit/practice_cubit.dart';
import '../features/practice/presentation/screens/practice_screen.dart';
import '../features/search/presentation/cubit/search_cubit.dart';
import '../features/search/presentation/screens/search_screen.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/cubit/settings_state.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/training/domain/repositories/progress_repository.dart';
import '../features/training/presentation/cubit/topic_cubit.dart';
import '../features/training/presentation/screens/topic_screen.dart';
import '../features/vacancy/presentation/cubit/vacancy_cubit.dart';
import '../features/vacancy/presentation/screens/vacancy_screen.dart';
import '../l10n/l10n.dart';

/// Rebuilds [builder] when AI availability changes.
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

/// Creates the application router from the initialized dependency container.
GoRouter createRouter(GetIt container) {
  final settings = container<SettingsCubit>();
  final catalog = container<CatalogReader>();
  final progress = container<ProgressReader>();
  ChatCubit createChatCubit(ChatCubitParameters parameters) =>
      container<ChatCubit>(param1: parameters);

  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    initialLocation: '/',
    errorBuilder: (context, state) => const NotFoundScreen(),
    routes: [
      _route(
        path: '/',
        builder: (context, state) => BlocProvider(
          create: (_) => container<HomeCubit>()..loadProgress(),
          child: _aiAware(
            settings,
            (aiDisabled) => HomeScreen(aiDisabled: aiDisabled),
          ),
        ),
      ),
      _route(
        path: '/vacancy',
        builder: (context, state) => _aiAware(
          settings,
          (aiDisabled) => BlocProvider(
            create: (_) => container<VacancyCubit>(),
            child: VacancyScreen(aiDisabled: aiDisabled),
          ),
        ),
      ),
      _route(
        path: '/search',
        builder: (context, state) => BlocProvider(
          create: (_) => container<SearchCubit>(),
          child: const SearchScreen(),
        ),
      ),
      _route(
        path: '/settings',
        builder: (context, state) =>
            BlocProvider.value(value: settings, child: const SettingsScreen()),
        routes: [
          _route(
            path: 'ai',
            builder: (context, state) => BlocProvider(
              create: (_) => container<AiSettingsCubit>(),
              child: const AiSettingsScreen(),
            ),
          ),
          _route(
            path: 'data',
            builder: (context, state) => BlocProvider(
              create: (_) => container<BackupCubit>(),
              child: const DataSettingsScreen(),
            ),
          ),
        ],
      ),
      _route(
        path: '/chat/free',
        builder: (context, state) => BlocProvider(
          create: (_) => container<ChatHistoryCubit>(),
          child: const ChatHistoryScreen(),
        ),
        routes: [
          _route(
            path: ':chatId',
            builder: (context, state) => ChatRouteContent.free(
              chatId: state.pathParameters['chatId'],
              createCubit: createChatCubit,
            ),
          ),
        ],
      ),
      _route(
        path: '/chat/create/:topicId',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          if (topic == null) return const NotFoundScreen();
          return ChatRouteContent.extendTopic(
            topic: topic,
            createCubit: createChatCubit,
          );
        },
      ),
      _route(
        path: '/chat/create',
        builder: (context, state) =>
            ChatRouteContent.createTopic(createCubit: createChatCubit),
      ),
      _route(
        path: '/chat/topic/:topicId',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          if (topic == null) return const NotFoundScreen();
          return ChatRouteContent.discussTopic(
            topic: topic,
            createCubit: createChatCubit,
          );
        },
      ),
      _route(
        path: '/chat/question/:topicId/:index',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          final index = int.tryParse(state.pathParameters['index']!) ?? 0;
          final question =
              topic == null || index < 0 || index >= topic.questions.length
              ? null
              : topic.questions[index];
          if (question == null) return const NotFoundScreen();
          final draft = state.extra is String ? state.extra! as String : '';
          return ChatRouteContent.discussQuestion(
            question: question,
            questionNumber: index + 1,
            draft: draft,
            createCubit: createChatCubit,
          );
        },
      ),
      _route(
        path: '/topic/:topicId',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          if (topic == null) return const NotFoundScreen();
          return _aiAware(
            settings,
            (aiDisabled) => BlocProvider(
              create: (_) => container<TopicCubit>(param1: topic.id),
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
                create: (_) => container<EditTopicCubit>(param1: topic.id),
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
                  .where((question) => question.id == questionId)
                  .firstOrNull;
              if (topic == null || question == null) {
                return const NotFoundScreen();
              }
              return ChatRouteContent.editQuestion(
                topic: topic,
                question: question,
                createCubit: createChatCubit,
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
                settings,
                (aiDisabled) => RepositoryProvider<ProgressReader>.value(
                  value: progress,
                  child: BlocProvider(
                    create: (_) => container<PracticeCubit>(
                      param1: topic,
                      param2: index.clamp(0, topic.questions.length - 1),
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
