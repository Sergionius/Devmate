import 'package:devmate/app/app.dart';
import 'package:devmate/app/router.dart';
import 'package:devmate/core/design_system/design_system.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/core/widgets/platform_ui.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/catalog/data/datasources/question_catalog.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/presentation/cubit/catalog_cubit.dart';
import 'package:devmate/features/settings/domain/entities/app_preferences.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:devmate/features/training/presentation/cubit/training_cubit.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_progress_repository.dart';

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

void main() {
  test(
    'router rejects a preferences repository not bound to settings',
    () async {
      final settingsPreferences = StaticPreferences();
      final otherPreferences = StaticPreferences();
      final settings = SettingsCubit(settingsPreferences);
      final training = TrainingCubit(FakeProgressRepository());
      final catalog = CatalogCubit(CatalogRepositoryImpl(baseTopics: []));
      addTearDown(settings.close);
      addTearDown(training.close);
      addTearDown(catalog.close);
      addTearDown(settingsPreferences.dispose);
      addTearDown(otherPreferences.dispose);

      expect(
        () => createRouter(
          training,
          LlmSettingsRepository(),
          catalog,
          settings: settings,
          preferences: otherPreferences,
        ),
        throwsArgumentError,
      );
    },
  );

  testWidgets(
    'home app bar exposes brand actions and enables status-bar scroll-to-top',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final model = TrainingCubit(FakeProgressRepository());
      await model.load();
      final app = DevmateApp(
        training: model,
        llmSettings: LlmSettingsRepository(),
        catalog: CatalogCubit(
          CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
        ),
        locale: const Locale('en'),
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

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

  testWidgets(
    'web home keeps the static brand header without a sliver app bar',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      debugDevmateSimulateWeb = true;
      addTearDown(() => debugDevmateSimulateWeb = false);
      final model = TrainingCubit(FakeProgressRepository());
      await model.load();
      final app = DevmateApp(
        training: model,
        llmSettings: LlmSettingsRepository(),
        catalog: CatalogCubit(
          CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
        ),
        locale: const Locale('en'),
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      expect(find.byType(SliverAppBar), findsNothing);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('devmate'), findsOneWidget);
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      expect(find.text('Search'), findsWidgets);
    },
  );

  testWidgets('practice deep link for an empty topic shows not found', (
    tester,
  ) async {
    final model = TrainingCubit(FakeProgressRepository());
    await model.load();
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final topic = await catalog.addUserTopic('Empty topic', '', []);
    final app = DevmateApp(
      training: model,
      llmSettings: LlmSettingsRepository(),
      catalog: CatalogCubit(catalog),
      locale: const Locale('en'),
    );
    await tester.pumpWidget(app);
    app.router.go('/topic/${topic.id}/practice/0');
    await tester.pumpAndSettle();
    expect(find.text('This page does not exist.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds a topic manually as the last tile with AI disabled', (
    tester,
  ) async {
    final model = TrainingCubit(FakeProgressRepository());
    await model.load();
    final catalog = CatalogRepositoryImpl(baseTopics: questionCatalogFor('en'));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final preferences = StaticPreferences();
    await tester.pumpWidget(
      DevmateApp(
        training: model,
        llmSettings: LlmSettingsRepository(),
        catalog: CatalogCubit(catalog),
        locale: const Locale('en'),
        settings: SettingsCubit(preferences, aiDisabled: true),
        preferences: preferences,
      ),
    );
    await tester.pumpAndSettle();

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

  testWidgets('shows topics and completes the self-assessment flow', (
    tester,
  ) async {
    final repository = FakeProgressRepository();
    final model = TrainingCubit(repository);
    await model.load();
    await tester.pumpWidget(
      DevmateApp(
        training: model,
        llmSettings: LlmSettingsRepository(),
        catalog: CatalogCubit(
          CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
        ),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();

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

    expect(model.state.progress.completed, 1);
    expect(model.state.progress.points, 5);
    expect(repository.stored['fe-1'], 5);
    await tester.ensureVisible(find.text('Next question'));
    await tester.tap(find.text('Next question'));
    await tester.pumpAndSettle();
    expect(find.text('How do debounce and throttle differ?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing the settings language switches the UI instantly', (
    tester,
  ) async {
    final repository = FakeProgressRepository();
    final model = TrainingCubit(repository);
    await model.load();
    final preferences = StaticPreferences();
    final settings = SettingsCubit(preferences, language: AppLanguage.english);
    await tester.pumpWidget(
      DevmateApp(
        training: model,
        llmSettings: LlmSettingsRepository(),
        catalog: CatalogCubit(
          CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
        ),
        settings: settings,
        preferences: preferences,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TECH INTERVIEW PREP'), findsOneWidget);

    await settings.changeLanguage(AppLanguage.russian);
    await tester.pumpAndSettle();

    final ruEyebrow = lookupAppLocalizations(const Locale('ru')).homeEyebrow;
    expect(find.text(ruEyebrow), findsOneWidget);
    expect(find.text('TECH INTERVIEW PREP'), findsNothing);
  });

  testWidgets('theme defaults to dark and switches instantly via settings', (
    tester,
  ) async {
    final repository = FakeProgressRepository();
    final model = TrainingCubit(repository);
    await model.load();
    final preferences = StaticPreferences();
    final settings = SettingsCubit(preferences);
    await tester.pumpWidget(
      DevmateApp(
        training: model,
        llmSettings: LlmSettingsRepository(),
        catalog: CatalogCubit(
          CatalogRepositoryImpl(baseTopics: questionCatalogFor('en')),
        ),
        settings: settings,
        preferences: preferences,
      ),
    );
    await tester.pumpAndSettle();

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
