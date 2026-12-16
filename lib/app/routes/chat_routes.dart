part of '../router.dart';

List<GoRoute> _chatRoutes(
  _RouteFactories factories,
  SettingsCubit settings,
  CatalogReader catalog,
  ChatCubit Function(ChatCubitParameters) createChatCubit,
) => [
  route(
    path: '/chat/free',
    builder: (context, state) => BlocProvider(
      create: (_) => factories.chatHistory(),
      child: const ChatHistoryScreen(),
    ),
    routes: [
      route(
        path: ':chatId',
        builder: (context, state) => ChatRouteContent.free(
          chatId: state.pathParameters['chatId'],
          createCubit: createChatCubit,
        ),
      ),
    ],
  ),
  route(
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
  route(
    path: '/chat/create',
    builder: (context, state) =>
        ChatRouteContent.createTopic(createCubit: createChatCubit),
  ),
  route(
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
  route(
    path: '/chat/question/:topicId/:index',
    builder: (context, state) {
      final topic = catalog.topicById(state.pathParameters['topicId']!);
      final index = int.tryParse(state.pathParameters['index']!) ?? 0;
      final question =
          topic == null || index < 0 || index >= topic.questions.length
          ? null
          : topic.questions[index];
      if (question == null) return const NotFoundScreen();
      final draft = switch (state.extra) {
        String value => value,
        _ => '',
      };
      return ChatRouteContent.discussQuestion(
        question: question,
        questionNumber: index + 1,
        draft: draft,
        createCubit: createChatCubit,
      );
    },
  ),
];
