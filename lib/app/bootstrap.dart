import 'package:material_ui/material_ui.dart';

import '../core/platform/app_environment.dart';
import '../features/catalog/data/datasources/question_catalog.dart';
import '../features/catalog/domain/repositories/catalog_repository.dart';
import '../features/settings/presentation/cubit/settings_cubit.dart';
import '../features/settings/presentation/preferences_locale.dart';
import '../features/training/domain/repositories/progress_repository.dart';
import 'app.dart';
import 'di/external_module.dart';
import 'di/injection.dart';
import 'router.dart';
import 'startup/startup_cubit.dart';

/// Initializes application dependencies and the startup sequence.
///
/// Preferences are loaded before selecting the catalog language. Startup
/// coordination lives in [StartupCubit], created here as its single owner:
/// it observes the typed result of the first catalog load attempt, starts
/// progress initialization only after the catalog snapshot is authoritative,
/// and creates and attaches the single application router after readiness.
/// A failed attempt keeps the app on the blocking startup error screen until
/// an explicit retry reuses these same dependencies. The catalog and
/// progress repositories are generated Injectable registrations; bootstrap
/// only assigns the runtime catalog language before they are first
/// resolved, so the generated configuration never constructs them early.
Future<DevmateApp> bootstrap() async {
  await configureDependencies();
  final environment = getIt<AppEnvironment>();
  final settings = getIt<SettingsCubit>();
  await settings.load();

  // The generated catalog registration is lazy: assigning the saved
  // language before the first resolution keeps catalog construction after
  // preference loading, and Flutter locale resolution stays in composition.
  final catalogLanguage =
      settings.state.language.locale?.languageCode ??
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  getIt<CatalogLanguageSelection>().baseTopics = questionCatalogFor(
    catalogLanguage,
  );

  // Authoritative catalog and progress repositories come from the generated
  // production registrations; progress shares the same catalog instance.
  final catalog = getIt<CatalogRepository>();
  final progress = getIt<ProgressRepository>();

  final startup = StartupCubit(
    catalog: catalog,
    progress: progress,
    environment: environment,
    createRouter: () => createRouter(getIt),
  );
  getIt.registerSingleton<StartupCubit>(
    startup,
    dispose: (_) => startup.close(),
  );

  // The first attempt is awaited so the first rendered frame is either the
  // normal application (unchanged successful startup experience) or the
  // blocking startup error screen; retries reuse these dependencies.
  await startup.initialize();
  return DevmateApp(
    startup: startup,
    environment: environment,
    settings: settings,
  );
}
