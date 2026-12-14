import 'package:injectable/injectable.dart';

import '../../domain/entities/app_preferences.dart';
import '../../domain/repositories/preferences_repository.dart';
import '../datasources/preferences_local_datasource.dart';

/// Local implementation of [PreferencesRepository] over SharedPreferences.
///
/// Loads fall back to the historical defaults for unknown or missing codes;
/// backup snapshots only accept known codes so a damaged file keeps the
/// current settings.
@LazySingleton(as: PreferencesRepository)
class PreferencesRepositoryImpl implements PreferencesRepository {
  PreferencesRepositoryImpl(this._datasource);

  final PreferencesLocalDatasource _datasource;

  @override
  Future<AppLanguage> loadLanguage() async =>
      AppLanguage.fromCode(await _datasource.readLocaleCode());

  @override
  Future<void> saveLanguage(AppLanguage language) =>
      _datasource.writeLocaleCode(language.code);

  @override
  Future<bool> loadAiDisabled() => _datasource.readAiDisabled();

  @override
  Future<void> saveAiDisabled(bool disabled) =>
      _datasource.writeAiDisabled(disabled);

  @override
  Future<AppThemePreference> loadTheme() async =>
      AppThemePreference.fromCode(await _datasource.readThemeCode());

  @override
  Future<void> saveTheme(AppThemePreference theme) =>
      _datasource.writeThemeCode(theme.code);

  @override
  Future<Map<String, dynamic>> exportBackup() async {
    final theme = await loadTheme();
    final language = await loadLanguage();
    final aiDisabled = await loadAiDisabled();
    return {
      'theme': theme.code,
      if (language.code != null) 'language': language.code,
      'aiDisabled': aiDisabled,
    };
  }

  @override
  Future<void> restoreBackup(Map<String, dynamic> json) async {
    if (json['theme'] is String) {
      final theme = _themeByCode(json['theme'] as String);
      if (theme != null) await saveTheme(theme);
    }
    if (json['language'] is String) {
      final language = _languageByCode(json['language'] as String);
      if (language != null) await saveLanguage(language);
    }
    if (json['aiDisabled'] is bool) {
      await saveAiDisabled(json['aiDisabled'] as bool);
    }
  }

  static AppThemePreference? _themeByCode(String code) {
    for (final theme in AppThemePreference.values) {
      if (theme.code == code) return theme;
    }
    return null;
  }

  static AppLanguage? _languageByCode(String code) {
    for (final language in AppLanguage.values) {
      if (language.code == code) return language;
    }
    return null;
  }
}
