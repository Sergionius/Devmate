import 'dart:async';
import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:devmate/core/design_system/design_system.dart';
import 'package:devmate/core/widgets/platform_ui.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/ai_settings/domain/repositories/ai_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/repositories/connection_tester.dart';
import 'package:devmate/features/ai_settings/presentation/cubit/ai_settings_cubit.dart';
import 'package:devmate/features/ai_settings/presentation/screens/ai_settings_screen.dart';
import 'package:devmate/features/backup/data/datasources/data_transfer.dart';
import 'package:devmate/features/backup/data/repositories/backup_codec_impl.dart';
import 'package:devmate/features/backup/domain/repositories/backup_file_transfer.dart';
import 'package:devmate/features/backup/domain/usecases/backup_coordinator.dart';
import 'package:devmate/features/backup/presentation/cubit/backup_cubit.dart';
import 'package:devmate/features/backup/presentation/screens/data_settings_screen.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_codec_impl.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/mappers/chat_message_mapper.dart';
import 'package:devmate/features/chat/data/repositories/connection_tester_impl.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/settings/data/datasources/preferences_local_datasource.dart';
import 'package:devmate/features/settings/data/repositories/preferences_repository_impl.dart';
import 'package:devmate/features/settings/domain/entities/app_preferences.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_state.dart';
import 'package:devmate/features/settings/presentation/preferences_locale.dart';
import 'package:devmate/features/settings/presentation/screens/settings_screen.dart';
import 'package:devmate/features/training/data/repositories/progress_repository_impl.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:devmate/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/fake_progress_repository.dart';
import '../support/memory_secure_storage.dart';
import '../support/result_helpers.dart';
import '../support/test_app.dart';

MaterialApp _routerApp(GoRouter router) => MaterialApp.router(
  theme: devmateTheme(),
  routerConfig: router,
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
);

Widget testDataSettingsScreen({
  required AiSettingsRepository settingsRepository,
  required CatalogRepository catalog,
  required ProgressRepository progressRepository,
  PreferencesRepository? appPreferences,
  ChatHistoryRepository? chatHistory,
  Future<String?> Function()? pickJsonFile,
  Future<void> Function(String, String)? shareJsonFile,
}) {
  final repository = BackupCoordinator(
    codec: const BackupCodecImpl(catalogCodec: CatalogCodecImpl()),
    catalogCodec: const CatalogCodecImpl(),
    aiSettings: settingsRepository,
    catalog: catalog,
    progress: progressRepository,
    preferences: appPreferences,
    chatHistory: chatHistory,
  );
  return BlocProvider(
    create: (_) => BackupCubit(
      repository,
      _CallbackBackupFileTransfer(
        pickJsonFile ?? () async => null,
        shareJsonFile ?? (_, _) async {},
      ),
    ),
    child: const DataSettingsScreen(),
  );
}

class _CallbackBackupFileTransfer implements BackupFileTransfer {
  const _CallbackBackupFileTransfer(this._pickJsonFile, this._shareJsonFile);

  final Future<String?> Function() _pickJsonFile;
  final Future<void> Function(String, String) _shareJsonFile;

  @override
  Future<String?> pickJsonFile() => _pickJsonFile();

  @override
  Future<void> shareJsonFile(String fileName, String content) =>
      _shareJsonFile(fileName, content);
}

Widget _aiSettingsScreen({
  required AiSettingsRepository settingsRepository,
  required ConnectionTester connectionTester,
}) => BlocProvider(
  create: (_) => AiSettingsCubit(settingsRepository, connectionTester),
  child: const AiSettingsScreen(),
);

Widget settingsScreen(SettingsCubit settings) =>
    BlocProvider.value(value: settings, child: const SettingsScreen());

PreferencesRepositoryImpl newPreferences() =>
    PreferencesRepositoryImpl(PreferencesLocalDatasource());

/// MaterialApp wired to the settings cubit the same way DevmateApp is, so
/// theme and language changes apply to the whole harness, not just the
/// screen under test.
Widget settingsApp(SettingsCubit settings) =>
    BlocBuilder<SettingsCubit, SettingsState>(
      bloc: settings,
      builder: (context, state) => MaterialApp(
        theme: devmateLightTheme(),
        darkTheme: devmateTheme(),
        themeMode: state.theme.mode,
        locale: state.language.locale ?? const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: settingsScreen(settings),
      ),
    );

void main() {
  tearDown(() {
    debugDevmateSimulateWeb = false;
  });

  /// Runs [body] with the given target platform, resetting the override
  /// inside the test body as required by the framework invariants.
  Future<void> withPlatform(
    WidgetTester tester,
    TargetPlatform? platform,
    Future<void> Function() body,
  ) async {
    debugDefaultTargetPlatformOverride = platform;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpAndSettle();
    }
  }

  testWidgets('reset progress only keeps topics and AI settings', (
    tester,
  ) async {
    final settings = LlmSettingsRepository(storage: MemorySecureStorage());
    const aiConfig = LlmSettings(
      baseUrl: 'https://example.org',
      model: 'test-model',
      apiKey: 'secret',
    );
    await settings.save(aiConfig);
    final catalog = CatalogRepositoryImpl();
    final topic = (await catalog.createTopic('Docker', 'Containers', [
      ('What is an image?', 'A template.'),
    ])).valueOrNull!;
    final progress = FakeProgressDatasource();
    final model = ProgressRepositoryImpl(
      localDatasource: progress,
      catalogRepository: catalog,
    );
    await model.load();
    await model.recordAnswer(topic.questions.single, knewAnswer: true);
    expect(model.progress.points, 10);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: testDataSettingsScreen(
          settingsRepository: settings,
          catalog: catalog,
          progressRepository: model,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.widgetWithText(OutlinedButton, 'Reset progress only');
    await tester.scrollUntilVisible(
      button,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button.first);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Questions, topics and AI settings will be kept'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(model.progress.points, 10);
    await tester.tap(button.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset progress only').last);
    await tester.pumpAndSettle();
    expect(model.progress.completed, 0);
    expect(model.progress.points, 0);
    expect(progress.stored, isEmpty);
    expect(
      catalog.topicById(topic.id)!.questions.single.prompt,
      'What is an image?',
    );
    final saved = (await settings.load()).valueOrNull!;
    expect(saved.toMap(), aiConfig.toMap());
  });

  testWidgets('provider selection saves API-key settings', (tester) async {
    final repo = LlmSettingsRepository(storage: MemorySecureStorage());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _aiSettingsScreen(
          settingsRepository: repo,
          connectionTester: const ConnectionTesterImpl(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<LlmPreset>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OpenAI').last);
    await tester.enterText(
      find.widgetWithText(TextField, 'API key'),
      'test-key',
    );
    await tester.scrollUntilVisible(
      find.text('Save'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final loaded = (await repo.load()).valueOrNull!;
    expect(loaded.baseUrl, 'https://api.openai.com/v1');
    expect(loaded.apiKey, 'test-key');
    expect(find.text('ChatGPT Codex (subscription)'), findsNothing);
  });

  testWidgets('LLM and web search checks show separate results', (
    tester,
  ) async {
    final repo = LlmSettingsRepository(storage: MemorySecureStorage());
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _aiSettingsScreen(
          settingsRepository: repo,
          connectionTester: const ConnectionTesterImpl(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Test connection'),
      120,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Test connection'));
    await tester.pumpAndSettle();
    expect(find.text('Fill in the URL, model and API key.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Test web search'),
      120,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Test web search'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your search API key'), findsOneWidget);
    expect(find.text('Fill in the URL, model and API key.'), findsOneWidget);
    expect(find.text('Model connection works ✓'), findsNothing);
    expect(find.text('Web search works ✓'), findsNothing);
  });

  testWidgets(
    'iOS search provider uses the same selection field and action sheet',
    (tester) async {
      await withPlatform(tester, TargetPlatform.iOS, () async {
        final repo = LlmSettingsRepository(storage: MemorySecureStorage());
        await tester.pumpWidget(
          MaterialApp(
            theme: devmateTheme(),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: _aiSettingsScreen(
              settingsRepository: repo,
              connectionTester: const ConnectionTesterImpl(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(DropdownButtonFormField<String>), findsNothing);
        final searchField = find.widgetWithText(
          DevmateSelectionField,
          'Search provider',
        );
        await tester.scrollUntilVisible(
          searchField,
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(searchField);
        await tester.pumpAndSettle();
        expect(find.byType(CupertinoActionSheet), findsOneWidget);
        expect(find.text('Exa').last, findsOneWidget);
        await tester.tap(find.text('Brave Search').last);
        await tester.pumpAndSettle();
        expect(find.byType(CupertinoActionSheet), findsNothing);
        expect(
          find.widgetWithText(DevmateSelectionField, 'Brave Search'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text('Save'),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(
          (await repo.loadSearchConfiguration()).valueOrNull!.provider.id,
          'brave',
        );
      });
    },
  );

  testWidgets('iOS provider uses an action sheet and applies the preset', (
    tester,
  ) async {
    await withPlatform(tester, TargetPlatform.iOS, () async {
      final repo = LlmSettingsRepository(storage: MemorySecureStorage());
      await tester.pumpWidget(
        MaterialApp(
          theme: devmateTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _aiSettingsScreen(
            settingsRepository: repo,
            connectionTester: const ConnectionTesterImpl(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DropdownButtonFormField<LlmPreset>), findsNothing);
      await tester.tap(find.widgetWithText(DevmateSelectionField, 'Provider'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActionSheet), findsOneWidget);
      await tester.tap(find.text('OpenAI').last);
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActionSheet), findsNothing);
      final baseUrlField = tester.widget<TextField>(
        find.byType(TextField).first,
      );
      expect(baseUrlField.controller!.text, 'https://api.openai.com/v1');
      expect(baseUrlField.decoration!.labelText, isNull);
      expect(baseUrlField.decoration!.hintText, 'Base URL');
      expect(find.byType(CupertinoSlidingSegmentedControl<bool>), findsNothing);
      expect(find.byType(CupertinoTextField), findsNothing);
      final modelField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Model'),
      );
      expect(modelField.decoration!.labelText, isNull);
      expect(modelField.decoration!.hintText, 'Model');
      final apiKeyField = tester.widget<TextField>(
        find.widgetWithText(TextField, 'API key'),
      );
      expect(apiKeyField.decoration!.labelText, isNull);
      expect(apiKeyField.decoration!.hintText, 'API key');
      expect(modelField.controller!.text, 'gpt-4.1-mini');
    });
  });

  testWidgets('switching language applies the locale and persists the choice', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    final preferences = newPreferences();
    final settings = SettingsCubit(preferences);

    await tester.pumpWidget(settingsApp(settings));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<AppLanguage>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    expect(settings.state.language, AppLanguage.english);
    expect((await preferences.loadLanguage()).valueOrNull, AppLanguage.english);
    final context = tester.element(find.byType(SettingsScreen));
    expect(Localizations.localeOf(context), const Locale('en'));
  });

  testWidgets('iOS language uses an action sheet and persists selection', (
    tester,
  ) async {
    await withPlatform(tester, TargetPlatform.iOS, () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({});
      final preferences = newPreferences();
      final settings = SettingsCubit(preferences);
      await tester.pumpWidget(settingsApp(settings));
      await tester.pumpAndSettle();
      expect(find.byType(DropdownButtonFormField<AppLanguage>), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, 'App language'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActionSheet), findsOneWidget);
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();
      expect(settings.state.language, AppLanguage.english);
      expect(
        (await preferences.loadLanguage()).valueOrNull,
        AppLanguage.english,
      );
    });
  });

  testWidgets('iOS theme uses an action sheet and applies instantly', (
    tester,
  ) async {
    await withPlatform(tester, TargetPlatform.iOS, () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({});
      final preferences = newPreferences();
      final settings = SettingsCubit(preferences);
      await tester.pumpWidget(settingsApp(settings));
      await tester.pumpAndSettle();
      expect(
        find.byType(DropdownButtonFormField<AppThemePreference>),
        findsNothing,
      );
      await tester.tap(find.widgetWithText(OutlinedButton, 'Appearance'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActionSheet), findsOneWidget);
      await tester.tap(find.text('Dark').last);
      await tester.pumpAndSettle();
      expect(settings.state.theme, AppThemePreference.dark);
      expect(
        (await preferences.loadTheme()).valueOrNull,
        AppThemePreference.dark,
      );
      final context = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(context).brightness, Brightness.dark);
    });
  });

  testWidgets('macOS choices open compact anchored menus and persist', (
    tester,
  ) async {
    await withPlatform(tester, TargetPlatform.macOS, () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({});
      final preferences = newPreferences();
      final settings = SettingsCubit(preferences);
      await tester.pumpWidget(settingsApp(settings));
      await tester.pumpAndSettle();
      expect(find.byType(DropdownButtonFormField<AppLanguage>), findsNothing);
      expect(find.byType(DevmateChoiceField<AppLanguage>), findsOneWidget);
      final languageField = find.widgetWithText(OutlinedButton, 'App language');
      final arrow = find.descendant(
        of: languageField,
        matching: find.byIcon(Icons.arrow_drop_down_rounded),
      );
      final fieldRight = tester.getTopRight(languageField).dx;
      expect(fieldRight - tester.getTopRight(arrow).dx, lessThanOrEqualTo(24));
      await tester.tap(languageField);
      await tester.pumpAndSettle();
      final menu = find.byType(MenuItemButton);
      expect(menu, findsNWidgets(3));
      expect(tester.getSize(menu.first).width, lessThanOrEqualTo(280));
      expect(
        (fieldRight - tester.getTopRight(menu.first).dx).abs(),
        lessThan(24),
      );
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();
      expect(settings.state.language, AppLanguage.english);
      expect(
        (await preferences.loadLanguage()).valueOrNull,
        AppLanguage.english,
      );
    });
  });

  testWidgets('macOS provider menu applies the selected preset', (
    tester,
  ) async {
    await withPlatform(tester, TargetPlatform.macOS, () async {
      final repo = LlmSettingsRepository(storage: MemorySecureStorage());
      await tester.pumpWidget(
        MaterialApp(
          theme: devmateTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _aiSettingsScreen(
            settingsRepository: repo,
            connectionTester: const ConnectionTesterImpl(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(DropdownButtonFormField<LlmPreset>), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Provider'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(llmPresets.length));
      await tester.tap(find.text('OpenAI').last);
      await tester.pumpAndSettle();
      final baseUrl = tester.widget<TextField>(find.byType(TextField).first);
      expect(baseUrl.controller!.text, 'https://api.openai.com/v1');
    });
  });

  testWidgets('macOS theme and search provider use the shared menus', (
    tester,
  ) async {
    await withPlatform(tester, TargetPlatform.macOS, () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({});
      final preferences = newPreferences();
      final settings = SettingsCubit(preferences);
      await tester.pumpWidget(settingsApp(settings));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Appearance'));
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(3));
      await tester.tap(find.text('Light').last);
      await tester.pumpAndSettle();
      expect(settings.state.theme, AppThemePreference.light);
      expect(
        (await preferences.loadTheme()).valueOrNull,
        AppThemePreference.light,
      );

      final repo = LlmSettingsRepository(storage: MemorySecureStorage());
      await tester.pumpWidget(
        MaterialApp(
          theme: devmateTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: _aiSettingsScreen(
            settingsRepository: repo,
            connectionTester: const ConnectionTesterImpl(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.widgetWithText(OutlinedButton, 'Search provider');
      await tester.scrollUntilVisible(
        search,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(search);
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(3));
      await tester.tap(find.text('Brave Search').last);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(OutlinedButton, 'Brave Search'),
        findsOneWidget,
      );
    });
  });

  testWidgets('theme dropdown on Android applies and persists', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    final preferences = newPreferences();
    final settings = SettingsCubit(preferences);
    await tester.pumpWidget(settingsApp(settings));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<AppThemePreference>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light').last);
    await tester.pumpAndSettle();
    expect(settings.state.theme, AppThemePreference.light);
    expect(
      (await preferences.loadTheme()).valueOrNull,
      AppThemePreference.light,
    );
    final context = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(context).brightness, Brightness.light);
  });

  testAppWidgets('settings overview links to the AI and data sections', (
    tester,
    harness,
  ) async {
    final model = FakeProgressRepository();
    await model.load();
    await harness.createApp(
      progressRepository: model,
      aiSettingsRepository: LlmSettingsRepository(
        storage: MemorySecureStorage(),
      ),
      catalog: CatalogRepositoryImpl(),
    );
    final router = harness.app.router;
    await tester.pumpWidget(_routerApp(router));
    await tester.pumpAndSettle();

    // The home gear opens the settings overview, not a concrete section.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/settings');
    expect(find.text('App language'), findsOneWidget);

    await tester.tap(find.text('AI provider'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/settings/ai');
    await tester.scrollUntilVisible(
      find.text('Save'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Save'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/settings');

    await tester.tap(find.text('Questions and data'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/settings/data');
    expect(find.text('Import JSON'), findsOneWidget);
  });

  testWidgets(
    'iOS import actions stay stacked and the sheet fills bottom inset',
    (tester) async {
      await withPlatform(tester, TargetPlatform.iOS, () async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        tester.view.viewPadding = const FakeViewPadding(bottom: 34);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewPadding);
        await tester.pumpWidget(
          MaterialApp(
            theme: devmateTheme(),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: testDataSettingsScreen(
              settingsRepository: LlmSettingsRepository(
                storage: MemorySecureStorage(),
              ),
              catalog: CatalogRepositoryImpl(),
              progressRepository: FakeProgressRepository(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Import JSON'));
        await tester.pumpAndSettle();
        final add = find.widgetWithText(FilledButton, 'Add');
        final replace = find.widgetWithText(OutlinedButton, 'Replace all');
        final cancel = find.widgetWithText(TextButton, 'Cancel');
        expect(add, findsOneWidget);
        expect(replace, findsOneWidget);
        expect(cancel, findsOneWidget);
        expect(tester.getTopLeft(add).dx, tester.getTopLeft(replace).dx);
        expect(tester.getTopLeft(replace).dx, tester.getTopLeft(cancel).dx);
        expect(
          tester.getBottomLeft(add).dy,
          lessThan(tester.getTopLeft(replace).dy),
        );
        expect(
          tester.getBottomLeft(replace).dy,
          lessThan(tester.getTopLeft(cancel).dy),
        );
        final sheet = find
            .ancestor(of: add, matching: find.byType(Material))
            .first;
        expect(tester.getBottomLeft(sheet).dy, 844);
        expect(tester.takeException(), isNull);
      });
    },
  );

  testWidgets('import dialog Add mode appends questions and keeps progress', (
    tester,
  ) async {
    final settings = LlmSettingsRepository(storage: MemorySecureStorage());
    final catalog = CatalogRepositoryImpl();
    final topic = (await catalog.createTopic('Docker', 'Containers', [
      ('What is an image?', 'A template.'),
    ])).valueOrNull!;
    final progress = FakeProgressDatasource();
    final model = ProgressRepositoryImpl(
      localDatasource: progress,
      catalogRepository: catalog,
    );
    await model.load();
    await model.recordAnswer(topic.questions.single, knewAnswer: true);
    expect(model.progress.points, 10);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: testDataSettingsScreen(
          settingsRepository: settings,
          catalog: catalog,
          progressRepository: model,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final importButton = find.text('Import JSON');
    await tester.scrollUntilVisible(
      importButton,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(importButton);
    await tester.pumpAndSettle();

    // Both modes and cancel are offered in the dialog.
    expect(find.widgetWithText(OutlinedButton, 'Add'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Replace all'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(
      dialogField,
      '{"version":1,"topics":[{"title":"Docker","description":"",'
      '"questions":[{"prompt":"What is a layer?","answer":"A step."}]}]}',
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Add'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Questions added; existing topics and progress'),
      findsOneWidget,
    );
    final docker = catalog.topics.where((t) => t.title == 'Docker').single;
    expect(docker.questions, hasLength(2));
    expect(docker.questions.last.prompt, 'What is a layer?');
    // Append keeps the recorded progress untouched.
    expect(model.progress.points, 10);
    expect(progress.stored, isNotEmpty);
  });

  testWidgets('import dialog Replace all resets catalog and progress', (
    tester,
  ) async {
    final settings = LlmSettingsRepository(storage: MemorySecureStorage());
    final catalog = CatalogRepositoryImpl();
    final topic = (await catalog.createTopic('Docker', 'Containers', [
      ('What is an image?', 'A template.'),
    ])).valueOrNull!;
    final progress = FakeProgressDatasource();
    final model = ProgressRepositoryImpl(
      localDatasource: progress,
      catalogRepository: catalog,
    );
    await model.load();
    await model.recordAnswer(topic.questions.single, knewAnswer: true);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: testDataSettingsScreen(
          settingsRepository: settings,
          catalog: catalog,
          progressRepository: model,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final importButton = find.text('Import JSON');
    await tester.scrollUntilVisible(
      importButton,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(importButton);
    await tester.pumpAndSettle();

    final dialogField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(
      dialogField,
      '{"version":1,"topics":[{"title":"Fresh Topic","description":"",'
      '"questions":[{"prompt":"Only question?","answer":"Yes."}]}]}',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Replace all'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Catalog replaced from JSON, progress reset'),
      findsOneWidget,
    );
    // Full replace behaves like the former import: user topics are swapped
    // and all recorded progress is cleared.
    expect(catalog.topics.map((t) => t.title), ['Fresh Topic']);
    expect(model.progress.points, 0);
    expect(progress.stored, isEmpty);
  });

  testWidgets('agent instruction section shows localized Share button', (
    tester,
  ) async {
    final settings = LlmSettingsRepository(storage: MemorySecureStorage());
    final catalog = CatalogRepositoryImpl();
    final progress = FakeProgressDatasource();
    final model = ProgressRepositoryImpl(
      localDatasource: progress,
      catalogRepository: catalog,
    );
    await model.load();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: testDataSettingsScreen(
          settingsRepository: settings,
          catalog: catalog,
          progressRepository: model,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final instruction = find.textContaining('Agent instruction:');
    await tester.scrollUntilVisible(
      instruction,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    // Localized share affordance next to the selectable instruction text;
    // the real system share sheet is never opened in the test.
    final shareButton = find.byTooltip('Share instruction');
    expect(shareButton, findsOneWidget);
    final row = find
        .ancestor(of: shareButton, matching: find.byType(Row))
        .first;
    expect(find.descendant(of: row, matching: instruction), findsOneWidget);
  });

  testWidgets('failed iOS reset never emits a success haptic', (tester) async {
    await withPlatform(tester, TargetPlatform.iOS, () async {
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler(SystemChannels.platform.name, (
        data,
      ) async {
        final call = const JSONMethodCodec().decodeMethodCall(data!);
        if (call.method == 'HapticFeedback.vibrate') calls.add(call);
        return null;
      });
      addTearDown(
        () =>
            messenger.setMockMessageHandler(SystemChannels.platform.name, null),
      );
      final catalog = CatalogRepositoryImpl();
      final model = FakeProgressRepository(failSave: true);
      await model.load();
      await tester.pumpWidget(
        MaterialApp(
          theme: devmateTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: testDataSettingsScreen(
            settingsRepository: LlmSettingsRepository(
              storage: MemorySecureStorage(),
            ),
            catalog: catalog,
            progressRepository: model,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('Reset progress only');
      await tester.scrollUntilVisible(
        button,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      // The backup section above made the button land at the very edge of
      // the viewport; make sure it is fully on screen before tapping.
      await tester.ensureVisible(button.first);
      await tester.pumpAndSettle();
      await tester.tap(button.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset progress only').last);
      await tester.pumpAndSettle();
      expect(find.text('Failed to reset progress'), findsOneWidget);
      expect(calls, isEmpty);
    });
  });

  testWidgets('reset confirmation on iOS uses the Cupertino contract', (
    tester,
  ) async {
    await withPlatform(tester, TargetPlatform.iOS, () async {
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler(SystemChannels.platform.name, (
        data,
      ) async {
        final call = const JSONMethodCodec().decodeMethodCall(data!);
        if (call.method == 'HapticFeedback.vibrate') calls.add(call);
        return null;
      });
      addTearDown(
        () =>
            messenger.setMockMessageHandler(SystemChannels.platform.name, null),
      );
      final settings = LlmSettingsRepository(storage: MemorySecureStorage());
      final catalog = CatalogRepositoryImpl();
      final topic = (await catalog.createTopic('Docker', 'Containers', [
        ('What is an image?', 'A template.'),
      ])).valueOrNull!;
      final progress = FakeProgressDatasource();
      final model = ProgressRepositoryImpl(
        localDatasource: progress,
        catalogRepository: catalog,
      );

      unawaited(model.load().then<void>((_) {}));
      await model.recordAnswer(topic.questions.single, knewAnswer: true);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: testDataSettingsScreen(
            settingsRepository: settings,
            catalog: catalog,
            progressRepository: model,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('Reset progress only');
      await tester.scrollUntilVisible(
        button,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(button.first);
      await tester.pumpAndSettle();
      // Platform contract: Cupertino alert, no Material dialog.
      expect(find.byType(CupertinoAlertDialog), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      // Cancel keeps the recorded progress.
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(model.progress.points, 10);
      expect(calls, isEmpty);

      // Confirm resets it.
      await tester.tap(button.first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset progress only').last);
      await tester.pumpAndSettle();
      expect(model.progress.points, 0);
      expect(calls.single.arguments, 'HapticFeedbackType.successNotification');
    });
  });

  testWidgets(
    'reset-all confirmation on web is a capped dialog with safe focus',
    (tester) async {
      debugDevmateSimulateWeb = true;
      final settings = LlmSettingsRepository(storage: MemorySecureStorage());
      final catalog = CatalogRepositoryImpl();
      final topic = (await catalog.createTopic('Docker', 'Containers', [
        ('What is an image?', 'A template.'),
      ])).valueOrNull!;
      final progress = FakeProgressDatasource();
      final model = ProgressRepositoryImpl(
        localDatasource: progress,
        catalogRepository: catalog,
      );

      unawaited(model.load().then<void>((_) {}));
      await model.recordAnswer(topic.questions.single, knewAnswer: true);

      await tester.pumpWidget(
        MaterialApp(
          theme: devmateTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: testDataSettingsScreen(
            settingsRepository: settings,
            catalog: catalog,
            progressRepository: model,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('Reset everything');
      await tester.scrollUntilVisible(
        button,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(button.first);
      await tester.pumpAndSettle();

      // Wide layout: themed dialog capped to a reasonable width.
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is ConstrainedBox && widget.constraints.maxWidth == 600,
        ),
        findsOneWidget,
      );
      // For a destructive confirm the keyboard focus lands on Cancel, so
      // pressing Enter performs the safer action on web.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(model.progress.points, 10);
    },
  );

  testWidgets('disabling AI hides the provider section and persists', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    final appPreferences = newPreferences();
    final settings = SettingsCubit(appPreferences);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: settingsScreen(settings),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Disable AI'), findsOneWidget);
    expect(find.text('AI provider'), findsOneWidget);
    expect(settings.state.aiDisabled, isFalse);

    await tester.tap(find.text('Disable AI'));
    await tester.pumpAndSettle();

    expect(settings.state.aiDisabled, isTrue);
    expect((await appPreferences.loadAiDisabled()).valueOrNull, isTrue);
    expect(find.text('AI provider'), findsNothing);
    expect(find.text('Questions and data'), findsOneWidget);

    await tester.tap(find.text('Disable AI'));
    await tester.pumpAndSettle();
    expect(settings.state.aiDisabled, isFalse);
    expect(find.text('AI provider'), findsOneWidget);
  });

  testWidgets('a saved "AI disabled" choice restores on open', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
    final appPreferences = newPreferences();
    await appPreferences.saveAiDisabled(true);
    final settings = SettingsCubit(appPreferences);
    await settings.load();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: settingsScreen(settings),
      ),
    );
    await tester.pumpAndSettle();

    expect(settings.state.aiDisabled, isTrue);
    expect(find.text('AI provider'), findsNothing);
  });

  group('file transfer and backup', () {
    late LlmSettingsRepository settings;
    late CatalogRepositoryImpl catalog;
    late FakeProgressDatasource progress;
    late ProgressRepository model;
    late PreferencesRepositoryImpl appPreferences;
    late InterviewTopic docker;

    Future<void> pumpScreen(
      WidgetTester tester, {
      Future<String?> Function()? pickJsonFile,
      void Function(String fileName, String content)? onShare,
      ChatHistoryRepository? chatHistory,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: testDataSettingsScreen(
            settingsRepository: settings,
            catalog: catalog,
            progressRepository: model,
            appPreferences: appPreferences,
            chatHistory: chatHistory,
            pickJsonFile: pickJsonFile ?? () async => null,
            shareJsonFile: (fileName, content) async =>
                onShare?.call(fileName, content),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    setUp(() async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({});
      settings = LlmSettingsRepository(storage: MemorySecureStorage());
      await settings.save(
        const LlmSettings(
          baseUrl: 'https://current.example/v1',
          model: 'current-model',
          apiKey: 'secret-key',
        ),
      );
      catalog = CatalogRepositoryImpl();
      docker = (await catalog.createTopic('Docker', 'Containers', [
        ('What is an image?', 'A template.'),
      ])).valueOrNull!;
      progress = FakeProgressDatasource();
      model = ProgressRepositoryImpl(
        localDatasource: progress,
        catalogRepository: catalog,
      );
      await model.load();
      await model.recordAnswer(docker.questions.single, knewAnswer: true);
      appPreferences = newPreferences();
      await appPreferences.saveTheme(AppThemePreference.dark);
    });

    /// scrollUntilVisible stops once a lazy ListView child is built, which
    /// can leave it just off-screen; ensureVisible brings it fully into view.
    Future<void> scrollTo(WidgetTester tester, String label) async {
      final finder = find.text(label);
      await tester.scrollUntilVisible(
        finder,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
    }

    /// The apply path runs through several awaits after the dialog closes;
    /// pump until the expected condition appears instead of one settle.
    Future<void> pumpUntil(
      WidgetTester tester,
      bool Function() condition,
    ) async {
      for (var i = 0; i < 40 && !condition(); i++) {
        // Escaping FakeAsync lets the dialog's async apply path actually run.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('export to file shares the catalog JSON', (tester) async {
      final shared = <String>[];
      await pumpScreen(
        tester,
        onShare: (fileName, content) => shared.add('$fileName|$content'),
      );
      await scrollTo(tester, 'Export to file');
      await tester.tap(find.text('Export to file'));
      await tester.pumpAndSettle();

      expect(shared, hasLength(1));
      final parts = shared.single.split('|');
      expect(parts.first, startsWith('devmate-questions-'));
      final exported = jsonDecode(parts.last) as Map<String, dynamic>;
      expect(exported['version'], 1);
      expect(
        (exported['topics'] as List).where(
          (topic) => (topic as Map<String, dynamic>)['title'] == 'Docker',
        ),
        isNotEmpty,
      );
    });

    testWidgets('export backup includes progress and never the API key', (
      tester,
    ) async {
      final shared = <String>[];
      await pumpScreen(
        tester,
        onShare: (fileName, content) => shared.add('$fileName|$content'),
      );
      await scrollTo(tester, 'Export everything');
      await tester.tap(find.text('Export everything'));
      await tester.pumpAndSettle();
      expect(find.text('Include general chat history'), findsOneWidget);
      await tester.tap(find.text('Export everything').last);
      await pumpUntil(tester, () => shared.isNotEmpty);

      expect(shared, hasLength(1));
      final parts = shared.single.split('|');
      expect(parts.first, startsWith('devmate-backup-'));
      final backup = DevmateBackup.parse(parts.last);
      expect(backup.scores[docker.questions.single.id], 10);
      expect(jsonEncode(backup.encode()), isNot(contains('secret-key')));
      final ai = backup.ai!;
      expect(ai['baseUrl'], 'https://current.example/v1');
      expect(ai['model'], 'current-model');
      expect(ai.containsKey('apiKey'), isFalse);
      expect(backup.preferences!['theme'], 'dark');
    });

    testWidgets('opt-in export includes stored chat, default does not', (
      tester,
    ) async {
      final history = ChatHistoryRepository(
        openDatabase: () =>
            databaseFactoryMemory.openDatabase('settings-export-history'),
      );
      await tester.runAsync(() async {
        final chat = await requireSuccess(history.create());
        await history.saveMessages(chat.id, [
          toChatMessage(LlmChatMessage(LlmRole.user, 'Private note')),
        ]);
      });
      final shared = <String>[];
      await pumpScreen(
        tester,
        chatHistory: history,
        onShare: (_, content) => shared.add(content),
      );
      await scrollTo(tester, 'Export everything');
      await tester.tap(find.text('Export everything'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Include general chat history'));
      await tester.pump();
      await tester.tap(find.text('Export everything').last);
      await pumpUntil(tester, () => shared.isNotEmpty);
      expect(
        DevmateBackup.parse(shared.single).chats!.single.messages.single.text,
        'Private note',
      );
    });

    testWidgets('restored preferences refresh the app state', (tester) async {
      final settingsCubit = SettingsCubit(appPreferences);
      addTearDown(settingsCubit.close);
      await settingsCubit.load();
      final backup = DevmateBackup(
        catalog: {'version': 1, 'topics': []},
        scores: const {},
        preferences: {'theme': 'light', 'aiDisabled': true},
      );
      await pumpScreen(tester, pickJsonFile: () async => backup.encode());
      await scrollTo(tester, 'Import backup');
      await tester.tap(find.text('Import backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replace everything'));
      await pumpUntil(tester, () => settingsCubit.state.aiDisabled);
      expect(settingsCubit.state.theme, AppThemePreference.light);
      expect(settingsCubit.state.aiDisabled, isTrue);
    });

    testWidgets('backup restore warns when a later write fails', (
      tester,
    ) async {
      final backup = DevmateBackup(
        catalog: {
          'version': 1,
          'topics': [
            {
              'id': 'partial',
              'title': 'Partial',
              'description': '',
              'questions': [],
            },
          ],
        },
        scores: const {},
      );
      progress.failSave = true;
      await pumpScreen(tester, pickJsonFile: () async => backup.encode());
      await scrollTo(tester, 'Import backup');
      await tester.tap(find.text('Import backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replace everything'));
      await pumpUntil(
        tester,
        () => find
            .textContaining('Some data may already have changed')
            .evaluate()
            .isNotEmpty,
      );
      expect(catalog.topicById('partial'), isNotNull);
      expect(
        find.textContaining('Some data may already have changed'),
        findsOneWidget,
      );
    });

    testWidgets('backup import replace restores IDs, progress and settings', (
      tester,
    ) async {
      final backup = DevmateBackup(
        catalog: {
          'version': 1,
          'topics': [
            {
              'id': 'topic-1',
              'title': 'Git',
              'description': 'VCS',
              'questions': [
                {
                  'id': 'q-rebase',
                  'prompt': 'What is a rebase?',
                  'answer': 'Rewriting history.',
                },
              ],
            },
          ],
        },
        scores: {'q-rebase': 10, 'q-unknown': 5},
        preferences: {'theme': 'light', 'aiDisabled': true},
        ai: {'baseUrl': 'https://backup.example/v1', 'model': 'backup-model'},
      );
      await pumpScreen(tester, pickJsonFile: () async => backup.encode());
      await scrollTo(tester, 'Import backup');
      await tester.tap(find.text('Import backup'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Topics in file: 1'), findsOneWidget);
      await tester.tap(find.text('Replace everything'));
      await pumpUntil(tester, () => catalog.topicById('topic-1') != null);

      final git = catalog.topicById('topic-1');
      expect(git, isNotNull);
      expect(git!.questions.single.id, 'q-rebase');
      expect(model.progress.scores, {'q-rebase': 10});
      expect(progress.stored, {'q-rebase': 10});
      expect(
        (await appPreferences.loadTheme()).valueOrNull,
        AppThemePreference.light,
      );
      expect((await appPreferences.loadAiDisabled()).valueOrNull, isTrue);
      final restoredAi = (await settings.load()).valueOrNull!;
      expect(restoredAi.baseUrl, 'https://backup.example/v1');
      expect(restoredAi.model, 'backup-model');
      expect(restoredAi.apiKey, 'secret-key');
      expect(find.textContaining('Backup restored'), findsOneWidget);
    });

    testWidgets('backup import merge keeps the better score per question', (
      tester,
    ) async {
      final backup = DevmateBackup(
        catalog: {
          'version': 1,
          'topics': [
            {
              'id': 'topic-2',
              'title': 'HTTP',
              'description': 'Protocol',
              'questions': [
                {
                  'id': 'q-status',
                  'prompt': 'What is 404?',
                  'answer': 'Not found.',
                },
              ],
            },
          ],
        },
        scores: {docker.questions.single.id: 5, 'q-status': 10},
      );
      await pumpScreen(tester, pickJsonFile: () async => backup.encode());
      await scrollTo(tester, 'Import backup');
      await tester.tap(find.text('Import backup'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Merge'));
      // The notice is the last step of the apply chain — waiting for it
      // proves the whole merge finished.
      await pumpUntil(
        tester,
        () => find
            .textContaining('Topics added. Existing questions')
            .evaluate()
            .isNotEmpty,
      );

      final http = catalog.topics.singleWhere((topic) => topic.title == 'HTTP');
      expect(http.questions.single.prompt, 'What is 404?');
      // Merge keeps IDs fresh for imported questions, so their backup
      // progress is not applied; existing questions keep the best score.
      expect(model.progress.scores[docker.questions.single.id], 10);
      expect(
        model.progress.scores.containsKey(http.questions.single.id),
        isFalse,
      );
      final ai = (await settings.load()).valueOrNull!;
      expect(ai.baseUrl, 'https://current.example/v1');
      expect(
        (await appPreferences.loadTheme()).valueOrNull,
        AppThemePreference.dark,
      );
      expect(
        find.textContaining('Topics added. Existing questions'),
        findsOneWidget,
      );
    });

    testWidgets('import from file prefills the dialog and appends', (
      tester,
    ) async {
      const incoming =
          '{"version":1,"topics":[{"title":"Kotlin","description":"Lang","questions":[{"prompt":"suspend?","answer":"Coroutines."}]}]}';
      await pumpScreen(tester, pickJsonFile: () async => incoming);
      await scrollTo(tester, 'Import from file');
      await tester.tap(find.text('Import from file'));
      await tester.pumpAndSettle();

      final controller = tester
          .widget<TextField>(find.byType(TextField).first)
          .controller;
      expect(controller!.text, incoming);
      await tester.tap(find.text('Add'));
      await pumpUntil(
        tester,
        () => catalog.topics.any((topic) => topic.title == 'Kotlin'),
      );

      expect(catalog.topics.any((topic) => topic.title == 'Kotlin'), isTrue);
      expect(model.progress.points, 10);
    });

    testWidgets('a foreign file shows a clear error and changes nothing', (
      tester,
    ) async {
      await pumpScreen(tester, pickJsonFile: () async => '{"hello": "world"}');
      await scrollTo(tester, 'Import backup');
      await tester.tap(find.text('Import backup'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Not a Devmate backup file'), findsOneWidget);
      expect(catalog.topicById('topic-1'), isNull);
      expect(model.progress.points, 10);
    });

    testWidgets('a broken catalog inside a valid backup shows a safe error', (
      tester,
    ) async {
      final broken = jsonEncode({
        'format': 'devmate-backup',
        'version': 1,
        'catalog': {
          'version': 1,
          'topics': [
            {'id': '', 'title': 'Git', 'description': '', 'questions': []},
          ],
        },
      });
      await pumpScreen(tester, pickJsonFile: () async => broken);
      await scrollTo(tester, 'Import backup');
      await tester.tap(find.text('Import backup'));
      await tester.pumpAndSettle();

      expect(find.text('Not a Devmate backup file'), findsOneWidget);
      // Nothing changed: built-ins plus the user topic from setUp remain.
      expect(catalog.topics.length, 11);
      expect(catalog.topics.where((topic) => topic.title == 'Git'), isEmpty);
      expect(model.progress.points, 10);
    });
  });
}
