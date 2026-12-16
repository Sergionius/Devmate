import 'dart:async';

import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/app_preferences.dart';
import '../../domain/repositories/preferences_repository.dart';
import '../datasources/preferences_local_datasource.dart';

/// SharedPreferences-backed implementation of [PreferencesRepository].
@LazySingleton(as: PreferencesRepository)
class PreferencesRepositoryImpl implements PreferencesRepository {
  PreferencesRepositoryImpl(this._datasource);

  final PreferencesLocalDatasource _datasource;
  final _changes = StreamController<AppPreferences>.broadcast();
  AppPreferences _snapshot = const AppPreferences(
    language: AppLanguage.system,
    theme: AppThemePreference.dark,
    aiDisabled: false,
  );

  @override
  AppPreferences get snapshot => _snapshot;

  @override
  Stream<AppPreferences> get changes => _changes.stream;

  @override
  Future<Result<AppLanguage>> loadLanguage() async {
    try {
      final value = _languageFromCode(await _datasource.readLocaleCode());
      _snapshot = _snapshot.copyWith(language: value);
      return Result.success(value);
    } on Exception {
      return const Result.failure(StorageFailure.read());
    }
  }

  @override
  Future<Result<void>> saveLanguage(AppLanguage language) async {
    try {
      await _datasource.writeLocaleCode(_languageCode(language));
      _snapshot = _snapshot.copyWith(language: language);
      return Result.voidSuccess();
    } on Exception {
      // Keep the in-memory preference aligned with the optimistic UI state;
      // the failed Result still explicitly reports that storage did not save.
      _snapshot = _snapshot.copyWith(language: language);
      return const Result.failure(StorageFailure.write());
    }
  }

  @override
  Future<Result<bool>> loadAiDisabled() async {
    try {
      final value = await _datasource.readAiDisabled();
      _snapshot = _snapshot.copyWith(aiDisabled: value);
      return Result.success(value);
    } on Exception {
      return const Result.failure(StorageFailure.read());
    }
  }

  @override
  Future<Result<void>> saveAiDisabled(bool disabled) async {
    try {
      await _datasource.writeAiDisabled(disabled);
      _snapshot = _snapshot.copyWith(aiDisabled: disabled);
      return Result.voidSuccess();
    } on Exception {
      _snapshot = _snapshot.copyWith(aiDisabled: disabled);
      return const Result.failure(StorageFailure.write());
    }
  }

  @override
  Future<Result<AppThemePreference>> loadTheme() async {
    try {
      final value = _themeFromCode(await _datasource.readThemeCode());
      _snapshot = _snapshot.copyWith(theme: value);
      return Result.success(value);
    } on Exception {
      return const Result.failure(StorageFailure.read());
    }
  }

  @override
  Future<Result<void>> saveTheme(AppThemePreference theme) async {
    try {
      await _datasource.writeThemeCode(_themeCode(theme));
      _snapshot = _snapshot.copyWith(theme: theme);
      return Result.voidSuccess();
    } on Exception {
      _snapshot = _snapshot.copyWith(theme: theme);
      return const Result.failure(StorageFailure.write());
    }
  }

  @override
  Future<Result<AppPreferencesBackup>> exportBackup() async {
    try {
      // Export the stored values without publishing a refresh event: a prior
      // failed write remains visible as an optimistic in-memory choice, while
      // the backup accurately reflects what is actually persisted.
      final theme = _themeFromCode(await _datasource.readThemeCode());
      final language = _languageFromCode(await _datasource.readLocaleCode());
      final aiDisabled = await _datasource.readAiDisabled();
      return Result.success(
        AppPreferencesBackup(
          theme: theme,
          language: language,
          aiDisabled: aiDisabled,
        ),
      );
    } on Exception {
      return const Result.failure(StorageFailure.read());
    }
  }

  @override
  Future<Result<void>> restoreBackup(AppPreferencesBackup? backup) async {
    if (backup == null || backup.isEmpty) return Result.voidSuccess();
    var changed = false;
    try {
      if (backup.theme case final theme?) {
        await _datasource.writeThemeCode(_themeCode(theme));
        _snapshot = _snapshot.copyWith(theme: theme);
        changed = true;
      }
      if (backup.language case final language?) {
        await _datasource.writeLocaleCode(_languageCode(language));
        _snapshot = _snapshot.copyWith(language: language);
        changed = true;
      }
      if (backup.aiDisabled case final disabled?) {
        await _datasource.writeAiDisabled(disabled);
        _snapshot = _snapshot.copyWith(aiDisabled: disabled);
        changed = true;
      }
      _publish(_snapshot);
      return Result.voidSuccess();
    } on Exception {
      // Successful writes are already merged into the latest snapshot; keep
      // concurrent updates to other fields and publish any partial restore.
      if (changed) _publish(_snapshot);
      return const Result.failure(StorageFailure.write());
    }
  }

  @override
  @disposeMethod
  Future<void> dispose() => _changes.close();

  void _publish(AppPreferences value) {
    _snapshot = value;
    if (!_changes.isClosed) _changes.add(value);
  }

  static String? _languageCode(AppLanguage language) => switch (language) {
    AppLanguage.system => null,
    AppLanguage.russian => 'ru',
    AppLanguage.english => 'en',
  };

  static AppLanguage _languageFromCode(String? code) => switch (code) {
    'ru' => AppLanguage.russian,
    'en' => AppLanguage.english,
    _ => AppLanguage.system,
  };

  static String _themeCode(AppThemePreference theme) => switch (theme) {
    AppThemePreference.dark => 'dark',
    AppThemePreference.light => 'light',
    AppThemePreference.system => 'system',
  };

  static AppThemePreference _themeFromCode(String? code) => switch (code) {
    'light' => AppThemePreference.light,
    'system' => AppThemePreference.system,
    _ => AppThemePreference.dark,
  };
}
