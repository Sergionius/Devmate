import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

CustomTransitionPage<Object?> routePage(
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

GoRoute route({
  required String path,
  required GoRouterWidgetBuilder builder,
  List<GoRoute> routes = const [],
}) => GoRoute(
  path: path,
  pageBuilder: (context, state) =>
      routePage(context, state, builder(context, state)),
  routes: routes,
);
