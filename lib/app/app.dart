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

/// Hosts the initialized router, shared application state, and platform theme.
class DevmateApp extends StatelessWidget {
  const DevmateApp({
    super.key,
    required this.router,
    required this.environment,
    required this.settings,
    required this.progress,
    this.locale,
  });

  final GoRouter router;
  final AppEnvironment environment;
  final SettingsCubit settings;
  final ProgressReader progress;
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    final hostTheme = environment.preferredTheme;
    return RepositoryProvider<ProgressReader>.value(
      value: progress,
      child: BlocProvider<SettingsCubit>.value(
        value: settings,
        child: ValueListenableBuilder<ThemeMode?>(
          valueListenable: hostTheme,
          builder: (context, hostMode, _) =>
              BlocBuilder<SettingsCubit, SettingsState>(
                bloc: settings,
                builder: (context, state) => _materialApp(
                  state.language.locale ?? locale,
                  effectiveThemeMode(state.theme.mode, hostMode),
                ),
              ),
        ),
      ),
    );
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
