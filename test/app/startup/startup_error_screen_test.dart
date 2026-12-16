import 'dart:async';

import 'package:devmate/app/startup/startup_cubit.dart';
import 'package:devmate/app/startup/startup_error_screen.dart';
import 'package:devmate/app/startup/startup_state.dart';
import 'package:devmate/core/platform/app_environment.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/catalog/data/datasources/question_catalog.dart';
import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:devmate/features/settings/domain/entities/app_preferences.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_progress_repository.dart';
import '../../support/test_app.dart';

/// Controlled datasource whose read can fail, be gated mid-flight, and
/// later recover, so the blocking startup error screen and the explicit
/// retry are exercised through the real application composition.
class _ControlledUserTopics implements UserTopicsDataSource {
  Object? loadError;

  /// Holds the read open so the initializing state can be observed.
  Completer<void>? loadGate;
  int loadCalls = 0;

  @override
  Future<List<Map<String, dynamic>>> load() async {
    loadCalls++;
    final gate = loadGate;
    if (gate != null) await gate.future;
    final error = loadError;
    if (error != null) throw error;
    return const [];
  }

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {}

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async => const {};

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async {}

  @override
  Future<Map<String, dynamic>> loadOverrides() async => const {};

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async {}
}

/// Progress double that counts initialization reads, proving none happen
/// while the catalog is unread and exactly one after a successful startup.
class _CountingProgress extends FakeProgressRepository {
  int loadCalls = 0;

  @override
  Future<Result<void>> load() async {
    loadCalls++;
    return super.load();
  }
}

/// Fixed preferences stub: saved Russian language and light theme, proving
/// both survive on the startup error screen.
class _LightRussianPreferences implements PreferencesRepository {
  @override
  AppPreferences get snapshot => const AppPreferences(
    language: AppLanguage.russian,
    theme: AppThemePreference.light,
    aiDisabled: false,
  );

  @override
  Stream<AppPreferences> get changes => const Stream.empty();

  @override
  Future<Result<AppLanguage>> loadLanguage() async =>
      const Result.success(AppLanguage.russian);

  @override
  Future<Result<void>> saveLanguage(AppLanguage language) async =>
      Result.voidSuccess();

  @override
  Future<Result<AppThemePreference>> loadTheme() async =>
      const Result.success(AppThemePreference.light);

  @override
  Future<Result<void>> saveTheme(AppThemePreference theme) async =>
      Result.voidSuccess();

  @override
  Future<Result<bool>> loadAiDisabled() async => const Result.success(false);

  @override
  Future<Result<void>> saveAiDisabled(bool disabled) async =>
      Result.voidSuccess();

  @override
  Future<Result<AppPreferencesBackup>> exportBackup() async =>
      const Result.success(AppPreferencesBackup());

  @override
  Future<Result<void>> restoreBackup(AppPreferencesBackup? backup) async =>
      Result.voidSuccess();

  @override
  Future<void> dispose() async {}
}

/// Stand-in host for screen-level tests; no router is ever attached because
/// every scenario keeps the catalog failing.
class _NoopEnvironment implements AppEnvironment {
  @override
  void attachRouter(GoRouter router) {}

  @override
  bool get isTelegram => false;

  @override
  ValueListenable<ThemeMode?> get preferredTheme => ValueNotifier(null);

  @override
  void ready() {}

  @override
  void dispose() {}
}

CatalogRepository _failingCatalog(_ControlledUserTopics storage) =>
    CatalogRepositoryImpl(
      userTopicsRepository: storage,
      baseTopics: questionCatalogFor('en'),
    );

Future<void> _pumpApp(
  TestAppHarness harness, {
  required CatalogRepository catalog,
  required ProgressRepository progress,
  SettingsCubit? settingsCubit,
  Locale? locale,
}) async {
  await harness.createApp(
    catalog: catalog,
    progressRepository: progress,
    aiSettingsRepository: LlmSettingsRepository(),
    settingsCubit: settingsCubit,
    locale: locale,
  );
  await harness.tester.pumpWidget(harness.app);
  await harness.tester.pumpAndSettle();
}

/// A startup cubit already in the failed state, backed by a real
/// persistent catalog whose storage read fails.
StartupCubit _failedCubit(_ControlledUserTopics storage) {
  final cubit = StartupCubit(
    catalog: _failingCatalog(storage),
    progress: _CountingProgress(),
    environment: _NoopEnvironment(),
    createRouter: () => throw UnimplementedError(
      'startup must not build a router while failed',
    ),
  );
  unawaited(cubit.initialize());
  return cubit;
}

MaterialApp _errorApp(StartupCubit cubit) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: BlocProvider<StartupCubit>.value(
    value: cubit,
    child: const StartupErrorScreen(),
  ),
);

FilledButton _retryButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Retry'));

void main() {
  testAppWidgets(
    'a failed startup shows the blocking error screen and a successful retry resumes the requested deep link',
    (tester, harness) async {
      final storage = _ControlledUserTopics()
        ..loadError = Exception('storage unavailable');
      final progress = _CountingProgress();
      await _pumpApp(
        harness,
        catalog: _failingCatalog(storage),
        progress: progress,
        locale: const Locale('en'),
      );
      // A deep link is requested while startup is blocked; nothing consumes
      // it because no application route exists yet.
      tester.platformDispatcher.defaultRouteNameTestValue = '/search';
      addTearDown(
        () => tester.platformDispatcher.defaultRouteNameTestValue = '/',
      );

      // The blocking error screen replaces all normal routes; neither Home
      // nor the requested deep link target was constructed, and progress
      // was not initialized against an unread catalog.
      expect(find.byType(StartupErrorScreen), findsOneWidget);
      expect(find.text("Couldn't start Devmate"), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Search'), findsNothing);
      expect(find.text('TECH INTERVIEW PREP'), findsNothing);
      expect(progress.loadCalls, 0);
      // No raw exception messages or storage details leak into the UI.
      expect(find.textContaining('storage unavailable'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);

      // The explicit retry reuses the same dependencies and resumes startup
      // at the originally requested deep link.
      storage.loadError = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.byType(StartupErrorScreen), findsNothing);
      expect(find.text('Search'), findsWidgets);
      expect(storage.loadCalls, 2);
      expect(progress.loadCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testAppWidgets(
    'the startup error screen respects the saved language and theme',
    (tester, harness) async {
      final storage = _ControlledUserTopics()
        ..loadError = Exception('storage unavailable');
      await _pumpApp(
        harness,
        catalog: _failingCatalog(storage),
        progress: _CountingProgress(),
        settingsCubit: SettingsCubit(_LightRussianPreferences()),
        locale: const Locale('en'),
      );

      expect(find.byType(StartupErrorScreen), findsOneWidget);
      expect(find.text('Не удалось запустить Devmate'), findsOneWidget);
      expect(find.text('Повторить'), findsOneWidget);
      final context = tester.element(find.byType(StartupErrorScreen));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('retry stays disabled while initialization is in progress', (
    tester,
  ) async {
    final storage = _ControlledUserTopics()
      ..loadError = Exception('storage unavailable');
    final cubit = _failedCubit(storage);
    await tester.pumpWidget(_errorApp(cubit));
    await tester.pumpAndSettle();

    expect(find.byType(StartupErrorScreen), findsOneWidget);
    expect(_retryButton(tester).onPressed, isNotNull);

    // A retry attempt gated mid-flight: the action disables and the
    // startup cubit suppresses duplicate requests.
    final gate = Completer<void>();
    storage.loadGate = gate;
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(_retryButton(tester).onPressed, isNull);

    // The attempt fails again once released; the action re-enables.
    gate.complete();
    await tester.pumpAndSettle();
    expect(cubit.state, isA<StartupFailed>());
    expect(_retryButton(tester).onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tapping retry re-attempts initialization through the existing cubit',
    (tester) async {
      final storage = _ControlledUserTopics()
        ..loadError = Exception('storage unavailable');
      final cubit = _failedCubit(storage);
      await tester.pumpWidget(_errorApp(cubit));
      await tester.pumpAndSettle();
      expect(storage.loadCalls, 1);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      // The retry ran against the same failing storage through the same
      // cubit and stayed on the blocking screen; no raw diagnostics show.
      expect(storage.loadCalls, 2);
      expect(cubit.state, isA<StartupFailed>());
      expect(find.byType(StartupErrorScreen), findsOneWidget);
      expect(find.textContaining('storage unavailable'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
