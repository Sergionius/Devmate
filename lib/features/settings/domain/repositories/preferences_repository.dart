import '../entities/app_preferences.dart';

/// Persistence contract for global application preferences.
///
/// Implementations live in the Data layer; the UI and Cubits depend only on
/// this contract. Storage keys and value formats must stay compatible with
/// preferences written by previous application versions.
abstract interface class PreferencesRepository {
  Future<AppLanguage> loadLanguage();

  Future<void> saveLanguage(AppLanguage language);

  Future<AppThemePreference> loadTheme();

  Future<void> saveTheme(AppThemePreference theme);

  Future<bool> loadAiDisabled();

  Future<void> saveAiDisabled(bool disabled);

  /// Serializable snapshot for a full backup; unknown-safe codes only.
  Future<Map<String, dynamic>> exportBackup();

  /// Applies a preferences snapshot from a backup; unknown or malformed
  /// values are ignored so a damaged snapshot keeps the current settings.
  Future<void> restoreBackup(Map<String, dynamic> json);
}
