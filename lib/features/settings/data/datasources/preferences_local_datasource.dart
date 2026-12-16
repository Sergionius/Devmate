import 'package:injectable/injectable.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences-backed storage for global preferences.
///
/// Key names and value encodings are part of the persisted contract with
/// previous application versions and must not change:
/// `app.locale` (`ru`/`en`, absent for system), `app.theme`
/// (`dark`/`light`/`system`), `app.aiDisabled` (bool, absent means false).
@lazySingleton
class PreferencesLocalDatasource {
  /// Storage opens lazily on the first access so that constructing the
  /// datasource never requires a configured platform (the router keeps a
  /// hidden default settings stack for tests without storage).
  PreferencesLocalDatasource();

  /// Alternative storage, mainly for tests.
  PreferencesLocalDatasource.withPreferences(SharedPreferencesAsync preferences)
    : _injected = preferences;

  SharedPreferencesAsync? _injected;
  SharedPreferencesAsync? _default;

  SharedPreferencesAsync get _preferences =>
      _injected ??= _default ??= SharedPreferencesAsync();

  static const _localeKey = 'app.locale';
  static const _aiDisabledKey = 'app.aiDisabled';
  static const _themeKey = 'app.theme';

  Future<String?> readLocaleCode() => _preferences.getString(_localeKey);

  Future<void> writeLocaleCode(String? code) => code == null
      ? _preferences.remove(_localeKey)
      : _preferences.setString(_localeKey, code);

  Future<String?> readThemeCode() => _preferences.getString(_themeKey);

  Future<void> writeThemeCode(String code) =>
      _preferences.setString(_themeKey, code);

  Future<bool> readAiDisabled() async =>
      await _preferences.getBool(_aiDisabledKey) ?? false;

  Future<void> writeAiDisabled(bool disabled) =>
      _preferences.setBool(_aiDisabledKey, disabled);
}
