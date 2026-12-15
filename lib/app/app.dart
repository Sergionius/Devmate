import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/platform/app_environment.dart';
import '../data/chat_history_repository.dart';
import '../features/ai_settings/domain/repositories/ai_settings_repository.dart';
import '../features/catalog/presentation/cubit/catalog_cubit.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/cubit/settings_state.dart';
import '../features/settings/presentation/preferences_locale.dart';
import '../features/training/presentation/cubit/training_cubit.dart';
import '../l10n/app_localizations.dart';
import 'router.dart';

/// Root application widget.
///
/// Owns the single [GoRouter] instance: the router is created once in the
/// constructor and reused across every theme and locale rebuild below, so
/// navigation state and deep links survive preference changes. The
/// application-scoped [SettingsCubit] drives the interface language and
/// theme through [BlocBuilder]; the Telegram host theme keeps precedence
/// over the saved preference. Dependencies are injected by the composition
/// root ([bootstrap]); widget tests construct the app directly with their
/// own instances. The host environment is attached to the router here
/// exactly once.
class DevmateApp extends StatelessWidget {
  DevmateApp({
    super.key,
    required TrainingCubit training,
    required AiSettingsRepository llmSettings,
    required CatalogCubit catalog,
    SettingsCubit? settings,
    this.locale,
    this.chatHistory,
    this.environment,
  }) : _settings = settings,
       router = createRouter(
         training,
         llmSettings,
         catalog,
         settings: settings,
         chatHistory: chatHistory,
       ) {
    environment?.attachRouter(router);
  }

  final GoRouter router;
  final AppEnvironment? environment;
  final Locale? locale;

  /// Application-scoped settings; `null` keeps the defaults (dark theme,
  /// system language) for tests that do not exercise preferences.
  final SettingsCubit? _settings;

  final ChatHistoryRepository? chatHistory;

  @override
  Widget build(BuildContext context) {
    final hostTheme = environment?.preferredTheme;
    if (hostTheme == null) return _buildApp(null);
    return ValueListenableBuilder<ThemeMode?>(
      valueListenable: hostTheme,
      builder: (context, mode, _) => _buildApp(mode),
    );
  }

  Widget _buildApp(ThemeMode? hostMode) {
    final settingsCubit = _settings;
    Widget app = _materialApp(
      locale,
      effectiveThemeMode(
        settingsCubit?.state.theme.mode ?? ThemeMode.dark,
        hostMode,
      ),
    );
    if (settingsCubit != null) {
      app = BlocBuilder<SettingsCubit, SettingsState>(
        bloc: settingsCubit,
        builder: (context, state) => _materialApp(
          state.language.locale ?? locale,
          effectiveThemeMode(state.theme.mode, hostMode),
        ),
      );
    }
    return app;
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
