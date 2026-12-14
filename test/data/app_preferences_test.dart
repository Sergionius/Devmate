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
    test('fromCode maps known codes and falls back to system', () {
      expect(AppLanguage.fromCode('ru'), AppLanguage.russian);
      expect(AppLanguage.fromCode('en'), AppLanguage.english);
      expect(AppLanguage.fromCode(null), AppLanguage.system);
      expect(AppLanguage.fromCode('de'), AppLanguage.system);
    });

    test('locale conversion: system yields null, others yield a locale', () {
      expect(AppLanguage.system.locale, isNull);
      expect(AppLanguage.russian.locale, const Locale('ru'));
      expect(AppLanguage.english.locale, const Locale('en'));
    });
  });

  group('PreferencesRepositoryImpl', () {
    test('defaults to system when nothing is saved', () async {
      final preferences = repository();
      expect(await preferences.loadLanguage(), AppLanguage.system);
    });

    test('saved language reads back', () async {
      final preferences = repository();
      await preferences.saveLanguage(AppLanguage.english);
      expect(await preferences.loadLanguage(), AppLanguage.english);
      await preferences.saveLanguage(AppLanguage.russian);
      expect(await preferences.loadLanguage(), AppLanguage.russian);
    });

    test('system removes the key: after en → system again', () async {
      final preferences = repository();
      await preferences.saveLanguage(AppLanguage.english);
      await preferences.saveLanguage(AppLanguage.system);
      expect(await preferences.loadLanguage(), AppLanguage.system);
    });

    test(
      'exportBackup uses the stable codes and omits the system language',
      () async {
        final preferences = repository();
        await preferences.saveLanguage(AppLanguage.english);
        await preferences.saveTheme(AppThemePreference.light);
        final snapshot = await preferences.exportBackup();
        expect(snapshot, {
          'theme': 'light',
          'language': 'en',
          'aiDisabled': false,
        });
      },
    );

    test('restoreBackup ignores unknown or malformed values', () async {
      final preferences = repository();
      await preferences.restoreBackup({
        'theme': 'sepia',
        'language': 42,
        'aiDisabled': 'yes',
      });
      expect(await preferences.loadTheme(), AppThemePreference.dark);
      expect(await preferences.loadLanguage(), AppLanguage.system);
      expect(await preferences.loadAiDisabled(), isFalse);
    });

    test('restoreBackup applies known values', () async {
      final preferences = repository();
      await preferences.restoreBackup({
        'theme': 'system',
        'language': 'ru',
        'aiDisabled': true,
      });
      expect(await preferences.loadTheme(), AppThemePreference.system);
      expect(await preferences.loadLanguage(), AppLanguage.russian);
      expect(await preferences.loadAiDisabled(), isTrue);
    });
  });

  group('AppThemePreference', () {
    test('fromCode maps known codes and falls back to dark', () {
      expect(AppThemePreference.fromCode('dark'), AppThemePreference.dark);
      expect(AppThemePreference.fromCode('light'), AppThemePreference.light);
      expect(AppThemePreference.fromCode('system'), AppThemePreference.system);
      expect(AppThemePreference.fromCode(null), AppThemePreference.dark);
      expect(AppThemePreference.fromCode('sepia'), AppThemePreference.dark);
    });

    test('mode conversion maps to ThemeMode values', () {
      expect(AppThemePreference.dark.mode, ThemeMode.dark);
      expect(AppThemePreference.light.mode, ThemeMode.light);
      expect(AppThemePreference.system.mode, ThemeMode.system);
    });

    test('defaults to dark when nothing is saved', () async {
      final preferences = repository();
      expect(await preferences.loadTheme(), AppThemePreference.dark);
    });

    test('saved theme reads back', () async {
      final preferences = repository();
      await preferences.saveTheme(AppThemePreference.light);
      expect(await preferences.loadTheme(), AppThemePreference.light);
      await preferences.saveTheme(AppThemePreference.system);
      expect(await preferences.loadTheme(), AppThemePreference.system);
      await preferences.saveTheme(AppThemePreference.dark);
      expect(await preferences.loadTheme(), AppThemePreference.dark);
    });
  });
}
