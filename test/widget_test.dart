import 'package:devmate/core/design_system/design_system.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/core/widgets/platform_ui.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/repositories/ai_settings_repository.dart';
import 'package:devmate/features/catalog/data/datasources/question_catalog.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:devmate/features/settings/domain/entities/app_preferences.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_progress_repository.dart';
import 'support/test_app.dart';

/// Preferences stub for tests that never touch storage: fixed defaults,
/// writes are discarded.
class StaticPreferences implements PreferencesRepository {
  StaticPreferences();

  @override
  AppPreferences get snapshot => const AppPreferences(
    language: AppLanguage.system,
    theme: AppThemePreference.dark,
    aiDisabled: false,
  );

  @override
  Stream<AppPreferences> get changes => const Stream.empty();

  @override
  Future<Result<AppLanguage>> loadLanguage() async =>
      const Result.success(AppLanguage.system);

  @override
  Future<Result<void>> saveLanguage(AppLanguage language) async =>
      Result.voidSuccess();

  @override
  Future<Result<AppThemePreference>> loadTheme() async =>
      const Result.success(AppThemePreference.dark);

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

Future<void> _pumpApp(
  TestAppHarness harness, {
  required CatalogRepository catalog,
  required ProgressRepository progress,
  required AiSettingsRepository aiSettings,
  SettingsCubit? settings,
  PreferencesRepository? preferences,
  Locale? locale,
}) async {
  await harness.createApp(
    catalog: catalog,
    progressRepository: progress,
    aiSettingsRepository: aiSettings,
    preferencesRepository: preferences,
    settingsCubit: settings,
    locale: locale,
  );
  await harness.tester.pumpWidget(harness.app);
  await harness.tester.pumpAndSettle();
}

void main() {
  testAppWidgets(
    'home app bar exposes brand actions and enables status-bar scroll-to-top',
    (tester, harness) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final progress = FakeProgressRepository();
      await progress.load();
      await _pumpApp(
        harness,
        progress: progress,
        aiSettings: LlmSettingsRepository(),
        catalog: CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
        locale: const Locale('en'),
      );
      final app = harness.app;

      expect(find.byType(SliverAppBar), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      expect(find.text('Search'), findsWidgets);
      app.router.go('/');
      await tester.pumpAndSettle();

      final scaffoldContext = tester.element(find.byType(Scaffold).first);
      final primary = PrimaryScrollController.maybeOf(scaffoldContext);
      expect(primary, isNotNull);
      expect(primary!.hasClients, isTrue);
      await tester.drag(
        find.text('TECH INTERVIEW PREP'),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      final position = primary.positions.first;
      expect(position.pixels, greaterThan(0));
      primary.animateTo(
        position.minScrollExtent,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCirc,
      );
      await tester.pumpAndSettle();
      expect(primary.positions.first.pixels, 0);
    },
  );

  testAppWidgets(
    'web home keeps the static brand header without a sliver app bar',
    (tester, harness) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      debugDevmateSimulateWeb = true;
      addTearDown(() => debugDevmateSimulateWeb = false);
      final progress = FakeProgressRepository();
      await progress.load();
      await _pumpApp(
        harness,
        progress: progress,
        aiSettings: LlmSettingsRepository(),
        catalog: CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
        locale: const Locale('en'),
      );

      expect(find.byType(SliverAppBar), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('devmate'), findsOneWidget);
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      expect(find.text('Search'), findsWidgets);
    },
  );

  testAppWidgets('practice deep link for an empty topic shows not found', (
    tester,
    harness,
  ) async {
    final progress = FakeProgressRepository();
    await progress.load();
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final topic = (await catalog.createTopic(
      'Empty topic',
      '',
      [],
    )).valueOrNull!;
    await _pumpApp(
      harness,
      progress: progress,
      aiSettings: LlmSettingsRepository(),
      catalog: catalog,
      locale: const Locale('en'),
    );
    final app = harness.app;
    app.router.go('/topic/${topic.id}/practice/0');
    await tester.pumpAndSettle();
    expect(find.text('This page does not exist.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testAppWidgets('adds a topic manually as the last tile with AI disabled', (
    tester,
    harness,
  ) async {
    final progress = FakeProgressRepository();
    await progress.load();
    final catalog = CatalogRepositoryImpl(baseTopics: questionCatalogFor('en'));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final preferences = StaticPreferences();
    await _pumpApp(
      harness,
      progress: progress,
      aiSettings: LlmSettingsRepository(),
      catalog: catalog,
      locale: const Locale('en'),
      preferences: preferences,
      settings: SettingsCubit(preferences, aiDisabled: true),
    );

    final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    expect(grid.delegate.estimatedChildCount, catalog.topics.length + 1);
    await tester.ensureVisible(find.text('Add topic'));
    await tester.pump();
    expect(find.text('Add topic'), findsOneWidget);
    await tester.tap(find.text('Add topic'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add topic').last);
    await tester.pumpAndSettle();
    expect(find.text('Enter a topic title.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'My own topic');
    await tester.enterText(find.byType(TextField).last, 'Practice without AI');
    await tester.tap(find.text('Add topic').last);
    await tester.pumpAndSettle();

    expect(catalog.topics.last.title, 'My own topic');
    expect(catalog.topics.last.questions, isEmpty);
    expect(find.text('Edit topic'), findsOneWidget);
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'A sample answer');
    await tester.enterText(
      find.byType(TextField).at(find.byType(TextField).evaluate().length - 2),
      'A sample question',
    );
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(catalog.topics.last.questions.single.prompt, 'A sample question');
    expect(tester.takeException(), isNull);
  });

  testAppWidgets('shows topics and completes the self-assessment flow', (
    tester,
    harness,
  ) async {
    final repository = FakeProgressRepository();
    await repository.load();
    await _pumpApp(
      harness,
      progress: repository,
      aiSettings: LlmSettingsRepository(),
      catalog: CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
      locale: const Locale('en'),
    );

    await tester.scrollUntilVisible(
      find.text('Pick a topic'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Pick a topic'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Frontend'),
      80,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Frontend'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Frontend'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Continue training'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Continue training'));
    await tester.pumpAndSettle();

    expect(find.text('Compare with reference'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('answer-field')), 'My answer');
    await tester.pump();
    tester.testTextInput.hide();
    await tester.ensureVisible(find.text('Compare with reference'));
    await tester.tap(find.text('Compare with reference'));
    await tester.pumpAndSettle();
    expect(find.text('REFERENCE ANSWER', skipOffstage: false), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Needs review'));
    await tester.tap(find.text('Needs review'));
    await tester.pumpAndSettle();
    expect(find.text('Consolidate · +5 XP'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('rewrite-field')),
      'The browser sends a request and builds the DOM',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Consolidate · +5 XP'));
    await tester.tap(find.text('Consolidate · +5 XP'));
    await tester.pumpAndSettle();

    expect(repository.progress.completed, 1);
    expect(repository.progress.points, 5);
    expect(repository.stored['fe-1'], 5);
    await tester.ensureVisible(find.text('Next question'));
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();
    expect(find.text('How do debounce and throttle differ?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testAppWidgets('changing the settings language switches the UI instantly', (
    tester,
    harness,
  ) async {
    final repository = FakeProgressRepository();
    await repository.load();
    final preferences = StaticPreferences();
    final settings = SettingsCubit(preferences, language: AppLanguage.english);
    await _pumpApp(
      harness,
      progress: repository,
      aiSettings: LlmSettingsRepository(),
      catalog: CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
      settings: settings,
      preferences: preferences,
    );

    expect(find.text('TECH INTERVIEW PREP'), findsOneWidget);

    await settings.changeLanguage(AppLanguage.russian);
    await tester.pumpAndSettle();

    final ruEyebrow = lookupAppLocalizations(const Locale('ru')).homeEyebrow;
    expect(find.text(ruEyebrow), findsOneWidget);
    expect(find.text('TECH INTERVIEW PREP'), findsNothing);
  });

  testAppWidgets('theme defaults to dark and switches instantly via settings', (
    tester,
    harness,
  ) async {
    final repository = FakeProgressRepository();
    await repository.load();
    final preferences = StaticPreferences();
    final settings = SettingsCubit(preferences);
    await _pumpApp(
      harness,
      progress: repository,
      aiSettings: LlmSettingsRepository(),
      catalog: CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
      settings: settings,
      preferences: preferences,
    );

    final context = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(Theme.of(context).scaffoldBackgroundColor, DevmateColors.canvas);

    await settings.changeTheme(AppThemePreference.light);
    await tester.pumpAndSettle();

    expect(Theme.of(context).brightness, Brightness.light);
    expect(Theme.of(context).scaffoldBackgroundColor, const Color(0xFFF7F9F6));

    await settings.changeTheme(AppThemePreference.system);
    await tester.pumpAndSettle();
    expect(Theme.of(context).brightness, Brightness.light);
  });
}
