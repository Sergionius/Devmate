part of '../router.dart';

List<GoRoute> _settingsRoutes(
  _RouteFactories factories,
  SettingsCubit settings,
  CatalogReader catalog,
  ChatCubit Function(ChatCubitParameters) createChatCubit,
) => [
  route(
    path: '/settings',
    builder: (context, state) =>
        BlocProvider.value(value: settings, child: const SettingsScreen()),
    routes: [
      route(
        path: 'ai',
        builder: (context, state) => BlocProvider(
          create: (_) => factories.aiSettings(),
          child: const AiSettingsScreen(),
        ),
      ),
      route(
        path: 'data',
        builder: (context, state) => BlocProvider(
          create: (_) => factories.backup(),
          child: const DataSettingsScreen(),
        ),
      ),
    ],
  ),
];
