part of '../router.dart';

List<GoRoute> _homeRoutes(
  _RouteFactories factories,
  SettingsCubit settings,
  CatalogReader catalog,
  ChatCubit Function(ChatCubitParameters) createChatCubit,
) => [
  route(
    path: '/',
    builder: (context, state) => BlocProvider(
      create: (_) => factories.home()..loadProgress(),
      child: _aiAware(
        settings,
        (aiDisabled) => HomeScreen(aiDisabled: aiDisabled),
      ),
    ),
  ),
  route(
    path: '/vacancy',
    builder: (context, state) => _aiAware(
      settings,
      (aiDisabled) => BlocProvider(
        create: (_) => factories.vacancy(),
        child: VacancyScreen(aiDisabled: aiDisabled),
      ),
    ),
  ),
  route(
    path: '/search',
    builder: (context, state) => BlocProvider(
      create: (_) => factories.search(),
      child: const SearchScreen(),
    ),
  ),
];
