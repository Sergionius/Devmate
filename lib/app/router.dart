import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../features/ai_settings/presentation/cubit/ai_settings_cubit.dart';
import '../features/ai_settings/presentation/screens/ai_settings_screen.dart';
import '../features/backup/presentation/cubit/backup_cubit.dart';
import '../features/backup/presentation/screens/data_settings_screen.dart';
import '../features/catalog/domain/entities/interview_topic.dart';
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
import '../features/training/presentation/cubit/topic_cubit.dart';
import '../features/training/presentation/screens/topic_screen.dart';
import '../features/vacancy/presentation/cubit/vacancy_cubit.dart';
import '../features/vacancy/presentation/screens/vacancy_screen.dart';
import '../l10n/l10n.dart';
import 'routes/route_page.dart';

part 'routes/home_routes.dart';
part 'routes/chat_routes.dart';
part 'routes/settings_routes.dart';
part 'routes/training_routes.dart';

/// Rebuilds [builder] when AI availability changes.
Widget _aiAware(
  SettingsCubit settings,
  Widget Function(bool aiDisabled) builder,
) => BlocSelector<SettingsCubit, SettingsState, bool>(
  bloc: settings,
  selector: (state) => state.aiDisabled,
  builder: (context, aiDisabled) => builder(aiDisabled),
);

/// Creates the application router from the initialized dependency container.
GoRouter createRouter(GetIt container) {
  final settings = container<SettingsCubit>();
  final catalog = container<CatalogReader>();
  ChatCubit createChatCubit(ChatCubitParameters parameters) =>
      container<ChatCubit>(param1: parameters);
  final factories = _RouteFactories(
    home: () => container<HomeCubit>(),
    vacancy: () => container<VacancyCubit>(),
    search: () => container<SearchCubit>(),
    chatHistory: () => container<ChatHistoryCubit>(),
    aiSettings: () => container<AiSettingsCubit>(),
    backup: () => container<BackupCubit>(),
    topic: (id) => container<TopicCubit>(param1: id),
    editTopic: (id) => container<EditTopicCubit>(param1: id),
    practice: (topic, index) =>
        container<PracticeCubit>(param1: topic, param2: index),
  );

  GoRouter.optionURLReflectsImperativeAPIs = true;
  return GoRouter(
    initialLocation: '/',
    errorBuilder: (context, state) => const NotFoundScreen(),
    routes: [
      ..._homeRoutes(factories, settings, catalog, createChatCubit),
      ..._chatRoutes(factories, settings, catalog, createChatCubit),
      ..._settingsRoutes(factories, settings, catalog, createChatCubit),
      ..._trainingRoutes(factories, settings, catalog, createChatCubit),
    ],
  );
}

class _RouteFactories {
  const _RouteFactories({
    required this.home,
    required this.vacancy,
    required this.search,
    required this.chatHistory,
    required this.aiSettings,
    required this.backup,
    required this.topic,
    required this.editTopic,
    required this.practice,
  });

  final HomeCubit Function() home;
  final VacancyCubit Function() vacancy;
  final SearchCubit Function() search;
  final ChatHistoryCubit Function() chatHistory;
  final AiSettingsCubit Function() aiSettings;
  final BackupCubit Function() backup;
  final TopicCubit Function(String id) topic;
  final EditTopicCubit Function(String id) editTopic;
  final PracticeCubit Function(InterviewTopic topic, int index) practice;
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
