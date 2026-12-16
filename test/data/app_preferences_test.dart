import 'package:devmate/features/settings/data/datasources/preferences_local_datasource.dart';
import 'package:devmate/features/settings/data/repositories/preferences_repository_impl.dart';
import 'package:devmate/features/settings/domain/entities/app_preferences.dart';
import 'package:devmate/features/settings/presentation/preferences_locale.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.withData({});
  });

  PreferencesRepositoryImpl repository() =>
      PreferencesRepositoryImpl(PreferencesLocalDatasource());

  group('AppLanguage', () {
    test('locale conversion: system yields null, others yield a locale', () {
      expect(AppLanguage.system.locale, isNull);
      expect(AppLanguage.russian.locale, const Locale('ru'));
      expect(AppLanguage.english.locale, const Locale('en'));
    });
  });

  group('PreferencesRepositoryImpl', () {
    test('defaults to system when nothing is saved', () async {
      final preferences = repository();
      expect(
        (await preferences.loadLanguage()).valueOrNull,
        AppLanguage.system,
      );
      await preferences.dispose();
    });

    test('saved language reads back', () async {
      final preferences = repository();
      expect(
        (await preferences.saveLanguage(AppLanguage.english)).isSuccess,
        isTrue,
      );
      expect(
        (await preferences.loadLanguage()).valueOrNull,
        AppLanguage.english,
      );
      await preferences.saveLanguage(AppLanguage.russian);
      expect(
        (await preferences.loadLanguage()).valueOrNull,
        AppLanguage.russian,
      );
      await preferences.dispose();
    });

    test('system removes the key: after en → system again', () async {
      final preferences = repository();
      await preferences.saveLanguage(AppLanguage.english);
      await preferences.saveLanguage(AppLanguage.system);
      expect(
        (await preferences.loadLanguage()).valueOrNull,
        AppLanguage.system,
      );
      await preferences.dispose();
    });

    test(
      'exportBackup returns a typed snapshot including system language',
      () async {
        final preferences = repository();
        await preferences.saveLanguage(AppLanguage.english);
        await preferences.saveTheme(AppThemePreference.light);
        final snapshot = (await preferences.exportBackup()).valueOrNull;
        expect(
          snapshot,
          const AppPreferencesBackup(
            theme: AppThemePreference.light,
            language: AppLanguage.english,
            aiDisabled: false,
          ),
        );
        await preferences.saveLanguage(AppLanguage.system);
        expect(
          (await preferences.exportBackup()).valueOrNull?.language,
          AppLanguage.system,
        );
        await preferences.dispose();
      },
    );

    test('restoreBackup changes only explicitly present values', () async {
      final preferences = repository();
      await preferences.saveLanguage(AppLanguage.english);
      await preferences.saveTheme(AppThemePreference.light);
      await preferences.restoreBackup(
        const AppPreferencesBackup(aiDisabled: true),
      );
      expect(
        (await preferences.loadTheme()).valueOrNull,
        AppThemePreference.light,
      );
      expect(
        (await preferences.loadLanguage()).valueOrNull,
        AppLanguage.english,
      );
      expect((await preferences.loadAiDisabled()).valueOrNull, isTrue);
      await preferences.dispose();
    });

    test('restoreBackup with null leaves all settings unchanged', () async {
      final preferences = repository();
      await preferences.saveTheme(AppThemePreference.system);
      await preferences.restoreBackup(null);
      expect(
        (await preferences.loadTheme()).valueOrNull,
        AppThemePreference.system,
      );
      await preferences.dispose();
    });

    test(
      'successful restore broadcasts the resolved shared snapshot',
      () async {
        final preferences = repository();
        final updates = expectLater(
          preferences.changes,
          emits(
            const AppPreferences(
              language: AppLanguage.russian,
              theme: AppThemePreference.system,
              aiDisabled: true,
            ),
          ),
        );
        await preferences.restoreBackup(
          const AppPreferencesBackup(
            language: AppLanguage.russian,
            theme: AppThemePreference.system,
            aiDisabled: true,
          ),
        );
        await updates;
        await preferences.dispose();
      },
    );
  });

  group('AppThemePreference', () {
    test('mode conversion maps to ThemeMode values', () {
      expect(AppThemePreference.dark.mode, ThemeMode.dark);
      expect(AppThemePreference.light.mode, ThemeMode.light);
      expect(AppThemePreference.system.mode, ThemeMode.system);
    });

    test('defaults to dark when nothing is saved', () async {
      final preferences = repository();
      expect(
        (await preferences.loadTheme()).valueOrNull,
        AppThemePreference.dark,
      );
      await preferences.dispose();
    });

    test('saved theme reads back', () async {
      final preferences = repository();
      await preferences.saveTheme(AppThemePreference.light);
      expect(
        (await preferences.loadTheme()).valueOrNull,
        AppThemePreference.light,
      );
      await preferences.saveTheme(AppThemePreference.system);
      expect(
        (await preferences.loadTheme()).valueOrNull,
        AppThemePreference.system,
      );
      await preferences.saveTheme(AppThemePreference.dark);
      expect(
        (await preferences.loadTheme()).valueOrNull,
        AppThemePreference.dark,
      );
      await preferences.dispose();
    });
  });
}
