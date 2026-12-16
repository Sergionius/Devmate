import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/platform/app_environment.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/cubit/settings_state.dart';
import '../features/settings/presentation/preferences_locale.dart';
import '../features/training/domain/repositories/progress_repository.dart';
import '../l10n/app_localizations.dart';
import 'startup/startup_cubit.dart';
import 'startup/startup_error_screen.dart';
import 'startup/startup_state.dart';

/// Hosts application-level state, theme, localization, and the startup gate.
///
/// While the startup cubit is initializing (first attempt or explicit retry)
/// no application route exists; a failed catalog initialization shows the
/// blocking [StartupErrorScreen]. The single application router is created
/// by the startup cubit exactly once after readiness and is exposed through
/// [router] for navigation and teardown.
class DevmateApp extends StatelessWidget {
  const DevmateApp({
    super.key,
    required this.startup,
    required this.environment,
    required this.settings,
    required this.progress,
    this.locale,
  });

  final StartupCubit startup;
  final AppEnvironment environment;
  final SettingsCubit settings;
  final ProgressReader progress;
  final Locale? locale;

  /// The application router created after startup readiness.
  GoRouter get router => switch (startup.state) {
    StartupReady(:final router) => router,
    _ => throw StateError(
      'The application router exists only after startup readiness',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final hostTheme = environment.preferredTheme;
    return BlocProvider<StartupCubit>.value(
      value: startup,
      child: RepositoryProvider<ProgressReader>.value(
        value: progress,
        child: BlocProvider<SettingsCubit>.value(
          value: settings,
          child: ValueListenableBuilder<ThemeMode?>(
            valueListenable: hostTheme,
            builder: (context, hostMode, _) =>
                BlocBuilder<SettingsCubit, SettingsState>(
                  bloc: settings,
                  builder: (context, state) {
                    final localeOverride = state.language.locale ?? locale;
                    final mode = effectiveThemeMode(state.theme.mode, hostMode);
                    return BlocBuilder<StartupCubit, StartupState>(
                      builder: (context, startup) => switch (startup) {
                        StartupReady(:final router) => _materialApp(
                          localeOverride: localeOverride,
                          mode: mode,
                          router: router,
                        ),
                        StartupFailed() => _materialApp(
                          localeOverride: localeOverride,
                          mode: mode,
                          home: const StartupErrorScreen(),
                        ),
                        StartupInitializing() => _materialApp(
                          localeOverride: localeOverride,
                          mode: mode,
                          home: const _StartupLoading(),
                        ),
                      },
                    );
                  },
                ),
          ),
        ),
      ),
    );
  }

  Widget _materialApp({
    Locale? localeOverride,
    required ThemeMode mode,
    GoRouter? router,
    Widget? home,
  }) {
    if (router != null) {
      return MaterialApp.router(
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
    return MaterialApp(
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
      home: home,
    );
  }
}

/// Minimal placeholder while a retry re-initializes the catalog; the first
/// attempt completes before the first frame, so this is normally unseen.
class _StartupLoading extends StatelessWidget {
  const _StartupLoading();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: DevmateSpinner(size: 28)));
}
