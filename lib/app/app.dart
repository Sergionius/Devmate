import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design_system/design_system.dart';
import '../core/platform/app_environment.dart';
import '../data/app_preferences.dart';
import '../data/chat_history_repository.dart';
import '../data/llm_settings.dart';
import '../data/topic_catalog.dart';
import '../l10n/app_localizations.dart';
import '../ui/training_view_model.dart';
import 'router.dart';

/// Root application widget.
///
/// Owns the single [GoRouter] instance: the router is created once in the
/// constructor and reused across every theme and locale rebuild below, so
/// navigation state and deep links survive preference changes. Dependencies
/// are injected by the composition root ([bootstrap]); widget tests construct
/// the app directly with their own instances. The host environment is
/// attached to the router here exactly once.
class DevmateApp extends StatelessWidget {
  DevmateApp({
    super.key,
    required TrainingViewModel viewModel,
    required LlmSettingsRepository llmSettings,
    required TopicCatalog catalog,
    this.locale,
    this.appLocale,
    this.aiDisabled,
    this.themeMode,
    this.appPreferences,
    this.chatHistory,
    this.environment,
  }) : router = createRouter(
         viewModel,
         llmSettings,
         catalog,
         appLocale: appLocale,
         aiDisabled: aiDisabled,
         themeMode: themeMode,
         appPreferences: appPreferences,
         chatHistory: chatHistory,
       ) {
    environment?.attachRouter(router);
  }

  final GoRouter router;
  final AppEnvironment? environment;
  final Locale? locale;

  final ValueNotifier<Locale?>? appLocale;

  final ValueNotifier<bool>? aiDisabled;

  final ValueNotifier<ThemeMode>? themeMode;

  final AppPreferencesRepository? appPreferences;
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
    final localeNotifier = appLocale;
    final modeNotifier = themeMode;
    ThemeMode initialMode() =>
        effectiveThemeMode(modeNotifier?.value ?? ThemeMode.dark, hostMode);

    Widget app = _materialApp(locale, initialMode());
    if (localeNotifier != null) {
      app = ValueListenableBuilder<Locale?>(
        valueListenable: localeNotifier,
        builder: (context, value, _) =>
            _materialApp(value ?? locale, initialMode()),
      );
    }
    if (modeNotifier != null) {
      if (localeNotifier != null) {
        app = ValueListenableBuilder<ThemeMode>(
          valueListenable: modeNotifier,
          builder: (context, mode, _) => ValueListenableBuilder<Locale?>(
            valueListenable: localeNotifier,
            builder: (context, value, _) => _materialApp(
              value ?? locale,
              effectiveThemeMode(mode, hostMode),
            ),
          ),
        );
      } else {
        app = ValueListenableBuilder<ThemeMode>(
          valueListenable: modeNotifier,
          builder: (context, mode, _) =>
              _materialApp(locale, effectiveThemeMode(mode, hostMode)),
        );
      }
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
