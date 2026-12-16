import 'dart:async';

import 'package:devmate/app/app.dart';
import 'package:devmate/app/startup/startup_cubit.dart';
import 'package:devmate/core/platform/app_environment.dart';
import 'package:devmate/features/ai_settings/domain/repositories/ai_settings_repository.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'test_dependencies.dart';

// addTearDown runs too late to drive futures created in the widget's fake clock.
void testAppWidgets(
  String description,
  Future<void> Function(WidgetTester tester, TestAppHarness harness) body,
) {
  testWidgets(description, (tester) async {
    final harness = TestAppHarness._(tester);
    try {
      await body(tester, harness);
    } finally {
      await harness._dispose();
    }
  });
}

class TestAppHarness {
  TestAppHarness._(this.tester);

  final WidgetTester tester;
  GetIt? _dependencies;
  late final DevmateApp app;

  Future<void> _dispose() async {
    final dependencies = _dependencies;
    if (dependencies == null) return;
    try {
      await tester.pumpWidget(const SizedBox.shrink());
    } finally {
      // Repository futures use fake time, but database cleanup also needs real
      // event-loop turns. Drive both until reset completes, not a fixed sleep.
      var done = false;
      final reset = disposeTestDependencies(dependencies)
          .timeout(
            const Duration(seconds: 5),
            onTimeout: () {
              throw TimeoutException(
                'Test app dependency disposal did not finish in 5s of virtual time',
              );
            },
          )
          .whenComplete(() => done = true);
      Future<void> driveCleanup() async {
        while (!done) {
          await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          await tester.pump(const Duration(milliseconds: 10));
        }
      }

      await Future.wait([reset, driveCleanup()], eagerError: true);
    }
  }

  Future<void> createApp({
    required CatalogRepository catalog,
    ProgressRepository? progressRepository,
    AiSettingsRepository? aiSettingsRepository,
    ChatHistoryRepository? chatHistoryRepository,
    PreferencesRepository? preferencesRepository,
    SettingsCubit? settingsCubit,
    Locale? locale,
  }) async {
    if (_dependencies != null) throw StateError('Test app already created');
    final dependencies = await createTestDependencies(
      catalog: catalog,
      progressRepository: progressRepository,
      aiSettingsRepository: aiSettingsRepository,
      chatHistoryRepository: chatHistoryRepository,
      preferencesRepository: preferencesRepository,
      settingsCubit: settingsCubit,
    );
    _dependencies = dependencies;
    final environment = dependencies<AppEnvironment>();
    final startup = dependencies<StartupCubit>();
    // The in-memory test catalog initializes immediately; a controlled
    // failing datasource keeps the app on the startup error screen so
    // startup failure and retry can be exercised through the real harness.
    await startup.initialize();
    app = DevmateApp(
      startup: startup,
      environment: environment,
      settings: dependencies<SettingsCubit>(),
      progress: dependencies<ProgressReader>(),
      locale: locale,
    );
  }
}
