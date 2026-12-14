import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/platform/app_environment.dart';
import '../data/app_preferences.dart';
import '../data/chat_history_repository.dart';
import '../data/llm_settings.dart';
import '../data/progress_repository.dart';
import '../data/question_catalog.dart';
import '../data/topic_catalog.dart';
import '../ui/training_view_model.dart';
import 'app.dart';
import 'di/injection.dart';

/// Application composition root.
///
/// Creates every application-scoped dependency exactly once and hands them
/// to [DevmateApp] through constructors:
///
/// - Application-scoped, owned by the container/this function for the whole
///   app run and never recreated by theme or locale rebuilds: the platform
///   environment ([AppEnvironment], registered in the DI container),
///   preferences, AI settings, the catalog, the training ViewModel (a legacy
///   dependency until its Cubit migration), chat history, and the preference
///   notifiers. Screens and route builders must never dispose these shared
///   instances.
/// - Screen-scoped: ViewModels and text/scroll controllers created inside a
///   screen's state are owned by that state and disposed with it.
///
/// The loading order is preserved from the previous `main()`: preferences
/// are read first (language, then AI availability, then theme), the saved
/// language selects the catalog language, the catalog is loaded, and only
/// then does training progress loading start.
Future<DevmateApp> bootstrap() async {
  await configureDependencies();
  final environment = getIt<AppEnvironment>();

  final llmSettings = LlmSettingsRepository();
  final appPreferences = AppPreferencesRepository();
  AppLanguage savedLanguage = AppLanguage.system;
  try {
    savedLanguage = await appPreferences.loadLanguage();
  } catch (error) {
    debugPrint('main: failed to read saved language: $error');
  }
  bool aiDisabled = false;
  try {
    aiDisabled = await appPreferences.loadAiDisabled();
  } catch (error) {
    debugPrint('main: failed to read AI-disabled setting: $error');
  }
  AppThemePreference savedTheme = AppThemePreference.dark;
  try {
    savedTheme = await appPreferences.loadTheme();
  } catch (error) {
    debugPrint('main: failed to read saved theme: $error');
  }
  final catalogLanguage =
      savedLanguage.locale?.languageCode ??
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final catalog = TopicCatalog(
    userTopicsRepository: LocalUserTopicsRepository(SharedPreferencesAsync()),
    baseTopics: questionCatalogFor(catalogLanguage),
  );

  await catalog.load();

  // Legacy ViewModel retained until the training feature migrates to a
  // Cubit; loading starts immediately as before.
  final viewModel = TrainingViewModel(
    LocalProgressRepository(SharedPreferencesAsync()),
    catalogRepository: catalog,
  );
  unawaited(viewModel.load());

  return DevmateApp(
    environment: environment,
    viewModel: viewModel,
    llmSettings: llmSettings,
    catalog: catalog,
    appLocale: ValueNotifier<Locale?>(savedLanguage.locale),
    aiDisabled: ValueNotifier<bool>(aiDisabled),
    themeMode: ValueNotifier<ThemeMode>(savedTheme.mode),
    appPreferences: appPreferences,
    chatHistory: ChatHistoryRepository(),
  );
}
