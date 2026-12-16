part of '../router.dart';

List<GoRoute> _trainingRoutes(
  _RouteFactories factories,
  SettingsCubit settings,
  CatalogReader catalog,
  ChatCubit Function(ChatCubitParameters) createChatCubit,
) => [
  route(
    path: '/topic/:topicId',
    builder: (context, state) {
      final topic = catalog.topicById(state.pathParameters['topicId']!);
      if (topic == null) return const NotFoundScreen();
      return _aiAware(
        settings,
        (aiDisabled) => BlocProvider(
          create: (_) => factories.topic(topic.id),
          child: TopicScreen(aiDisabled: aiDisabled),
        ),
      );
    },
    routes: [
      route(
        path: 'edit',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          if (topic == null) return const NotFoundScreen();
          return BlocProvider(
            create: (_) => factories.editTopic(topic.id),
            child: const EditTopicScreen(),
          );
        },
      ),
      route(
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
      route(
        path: 'practice/:index',
        builder: (context, state) {
          final topic = catalog.topicById(state.pathParameters['topicId']!);
          if (topic == null || topic.questions.isEmpty) {
            return const NotFoundScreen();
          }
          final index = int.tryParse(state.pathParameters['index']!) ?? 0;
          return _aiAware(
            settings,
            (aiDisabled) => BlocProvider(
              create: (_) => factories.practice(
                topic,
                index.clamp(0, topic.questions.length - 1),
              ),
              child: PracticeScreen(aiDisabled: aiDisabled),
            ),
          );
        },
      ),
    ],
  ),
];
