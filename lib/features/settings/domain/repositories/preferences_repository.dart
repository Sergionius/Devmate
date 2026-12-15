import '../../../../core/result/result.dart';
import '../entities/app_preferences.dart';

/// Persistence contract for global application preferences.
abstract interface class PreferencesRepository {
  /// Latest in-memory snapshot; defaults are available before first load.
  AppPreferences get snapshot;

  /// Emits snapshots after a successful backup restoration.
  ///
  /// Ordinary reads and saves update their callers' state directly; they must
  /// not echo full snapshots while independent optimistic changes may be in
  /// flight.
  Stream<AppPreferences> get changes;

  Future<Result<AppLanguage>> loadLanguage();
  Future<Result<void>> saveLanguage(AppLanguage language);
  Future<Result<AppThemePreference>> loadTheme();
  Future<Result<void>> saveTheme(AppThemePreference theme);
  Future<Result<bool>> loadAiDisabled();
  Future<Result<void>> saveAiDisabled(bool disabled);
  Future<Result<AppPreferencesBackup>> exportBackup();
  Future<Result<void>> restoreBackup(AppPreferencesBackup? backup);

  /// Releases the shared preference-change stream.
  Future<void> dispose();
}
