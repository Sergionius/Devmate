import 'dart:async';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/settings/data/datasources/preferences_local_datasource.dart';
import 'package:devmate/features/settings/data/repositories/preferences_repository_impl.dart';
import 'package:devmate/features/settings/domain/entities/app_preferences.dart';
import 'package:devmate/features/settings/domain/repositories/preferences_repository.dart';
import 'package:devmate/features/settings/presentation/cubit/settings_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _GatedThemeDatasource extends PreferencesLocalDatasource {
  final themeWriteStarted = Completer<void>();
  final themeWriteGate = Completer<void>();

  @override
  Future<String?> readLocaleCode() async => null;

  @override
  Future<String?> readThemeCode() async => 'dark';

  @override
  Future<bool> readAiDisabled() async => false;

  @override
  Future<void> writeThemeCode(String code) async {
    themeWriteStarted.complete();
    await themeWriteGate.future;
  }

  @override
  Future<void> writeLocaleCode(String? code) async {}

  @override
  Future<void> writeAiDisabled(bool disabled) async {}
}

class _FailingThemeDatasource extends PreferencesLocalDatasource {
  @override
  Future<String?> readLocaleCode() async => null;

  @override
  Future<String?> readThemeCode() async => 'dark';

  @override
  Future<bool> readAiDisabled() async => false;

  @override
  Future<void> writeThemeCode(String code) async =>
      throw Exception('theme write failed');
}

/// A datasource misuse: a programming error, not expected storage trouble.
class _BrokenThemeDatasource extends PreferencesLocalDatasource {
  @override
  Future<String?> readLocaleCode() async => null;

  @override
  Future<String?> readThemeCode() async => 'dark';

  @override
  Future<bool> readAiDisabled() async => false;

  @override
  Future<void> writeThemeCode(String code) async => throw StateError('broken');
}

class _FailingReadDatasource extends PreferencesLocalDatasource {
  _FailingReadDatasource({this.programmingError = false});

  final bool programmingError;

  @override
  Future<String?> readLocaleCode() async => programmingError
      ? throw StateError('broken read')
      : throw Exception('storage unavailable');
}

class _Preferences implements PreferencesRepository {
  AppPreferences current = const AppPreferences(
    language: AppLanguage.system,
    theme: AppThemePreference.dark,
    aiDisabled: false,
  );
  final updates = StreamController<AppPreferences>.broadcast();
  bool failLanguageRead = false;
  bool failAiRead = false;
  bool failThemeWrite = false;
  Completer<void>? themeSaveGate;

  @override
  AppPreferences get snapshot => current;

  @override
  Stream<AppPreferences> get changes => updates.stream;

  @override
  Future<Result<AppLanguage>> loadLanguage() async => failLanguageRead
      ? const Result.failure(StorageFailure.read())
      : Result.success(current.language);

  @override
  Future<Result<void>> saveLanguage(AppLanguage language) async {
    current = current.copyWith(language: language);
    return Result.voidSuccess();
  }

  @override
  Future<Result<AppThemePreference>> loadTheme() async =>
      Result.success(current.theme);

  @override
  Future<Result<void>> saveTheme(AppThemePreference theme) async {
    if (themeSaveGate case final gate?) await gate.future;
    if (failThemeWrite) {
      current = current.copyWith(theme: theme);
      return const Result.failure(StorageFailure.write());
    }
    return _saveTheme(theme);
  }

  Result<void> _saveTheme(AppThemePreference theme) {
    current = current.copyWith(theme: theme);
    return Result.voidSuccess();
  }

  @override
  Future<Result<bool>> loadAiDisabled() async => failAiRead
      ? const Result.failure(StorageFailure.read())
      : Result.success(current.aiDisabled);

  @override
  Future<Result<void>> saveAiDisabled(bool disabled) async {
    current = current.copyWith(aiDisabled: disabled);
    return Result.voidSuccess();
  }

  @override
  Future<Result<AppPreferencesBackup>> exportBackup() async =>
      const Result.success(AppPreferencesBackup());

  @override
  Future<Result<void>> restoreBackup(AppPreferencesBackup? backup) async {
    current = current.copyWith(
      language: backup?.language,
      theme: backup?.theme,
      aiDisabled: backup?.aiDisabled,
    );
    updates.add(current);
    return Result.voidSuccess();
  }

  @override
  Future<void> dispose() => updates.close();
}

void main() {
  test('reports whether the router can share its restore stream', () async {
    final repository = _Preferences();
    final cubit = SettingsCubit(repository);
    final otherRepository = _Preferences();
    expect(cubit.isBoundTo(repository), isTrue);
    expect(cubit.isBoundTo(otherRepository), isFalse);
    await cubit.close();
    await otherRepository.dispose();
    await repository.dispose();
  });

  test(
    'each failed preference read independently keeps its current value',
    () async {
      final repository = _Preferences()
        ..failLanguageRead = true
        ..failAiRead = true
        ..current = const AppPreferences(
          language: AppLanguage.english,
          theme: AppThemePreference.system,
          aiDisabled: true,
        );
      final cubit = SettingsCubit(repository);

      await cubit.load();

      expect(cubit.state.language, AppLanguage.english);
      expect(cubit.state.theme, AppThemePreference.system);
      expect(cubit.state.aiDisabled, isTrue);
      await cubit.close();
      await repository.dispose();
    },
  );

  test('concurrent field saves do not echo stale snapshots', () async {
    final repository = _Preferences()..themeSaveGate = Completer<void>();
    final cubit = SettingsCubit(repository);

    final themeSave = cubit.changeTheme(AppThemePreference.light);
    await cubit.changeLanguage(AppLanguage.russian);
    expect(cubit.state.theme, AppThemePreference.light);
    expect(cubit.state.language, AppLanguage.russian);

    repository.themeSaveGate!.complete();
    await themeSave;
    expect(cubit.state.theme, AppThemePreference.light);
    expect(cubit.state.language, AppLanguage.russian);
    await cubit.close();
    await repository.dispose();
  });

  test(
    'successful restore snapshots update settings without a callback',
    () async {
      final repository = _Preferences();
      final cubit = SettingsCubit(repository);
      await repository.restoreBackup(
        const AppPreferencesBackup(
          language: AppLanguage.russian,
          theme: AppThemePreference.light,
          aiDisabled: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.language, AppLanguage.russian);
      expect(cubit.state.theme, AppThemePreference.light);
      expect(cubit.state.aiDisabled, isTrue);
      await cubit.close();
      await repository.dispose();
    },
  );

  test(
    'restore merges against the latest snapshot after an awaited write',
    () async {
      final datasource = _GatedThemeDatasource();
      final repository = PreferencesRepositoryImpl(datasource);
      final cubit = SettingsCubit(repository);

      final restore = repository.restoreBackup(
        const AppPreferencesBackup(
          theme: AppThemePreference.light,
          aiDisabled: true,
        ),
      );
      await datasource.themeWriteStarted.future;
      await cubit.changeLanguage(AppLanguage.russian);
      datasource.themeWriteGate.complete();
      await restore;
      await Future<void>.delayed(Duration.zero);

      expect(repository.snapshot.language, AppLanguage.russian);
      expect(repository.snapshot.theme, AppThemePreference.light);
      expect(cubit.state.language, AppLanguage.russian);
      expect(cubit.state.theme, AppThemePreference.light);
      expect(cubit.state.aiDisabled, isTrue);
      await cubit.close();
      await repository.dispose();
    },
  );

  test('backup export cannot roll back an optimistic unsaved value', () async {
    final repository = PreferencesRepositoryImpl(_FailingThemeDatasource());
    final cubit = SettingsCubit(repository);

    await cubit.changeTheme(AppThemePreference.light);
    final backup = await repository.exportBackup();
    await Future<void>.delayed(Duration.zero);

    expect(backup.valueOrNull?.theme, AppThemePreference.dark);
    expect(cubit.state.theme, AppThemePreference.light);
    await cubit.close();
    await repository.dispose();
  });

  test('failed save stays visible after a later repository update', () async {
    final repository = _Preferences()..failThemeWrite = true;
    final cubit = SettingsCubit(repository);

    await cubit.changeTheme(AppThemePreference.light);

    await cubit.changeLanguage(AppLanguage.russian);

    expect(cubit.state.theme, AppThemePreference.light);
    expect(cubit.state.language, AppLanguage.russian);
    expect(repository.snapshot.theme, AppThemePreference.light);
    await cubit.close();
    await repository.dispose();
  });

  test('optimistic choices survive a failed infrastructure write', () async {
    final repository = PreferencesRepositoryImpl(_FailingThemeDatasource());
    final cubit = SettingsCubit(repository);

    await cubit.changeTheme(AppThemePreference.light);

    // The optimistic choice stays applied while the repository keeps
    // reporting the failed persistence as an explicit typed failure.
    expect(cubit.state.theme, AppThemePreference.light);
    final persisted = await repository.saveTheme(AppThemePreference.light);
    expect(persisted, isA<Failure<void>>());
    expect(persisted.failureOrNull, isA<StorageFailure>());
    expect(persisted.failureOrNull?.code, AppFailureCode.storageWrite);
    await cubit.close();
    await repository.dispose();
  });

  test('unexpected datasource errors propagate and keep the choice', () async {
    final repository = PreferencesRepositoryImpl(_BrokenThemeDatasource());
    final cubit = SettingsCubit(repository);

    await expectLater(
      cubit.changeTheme(AppThemePreference.light),
      throwsStateError,
    );
    expect(cubit.state.theme, AppThemePreference.light);
    await cubit.close();
    await repository.dispose();
  });

  test(
    'datasource reads map to typed failures; errors stay observable',
    () async {
      final repository = PreferencesRepositoryImpl(_FailingReadDatasource());
      final language = await repository.loadLanguage();
      expect(language, isA<Failure<AppLanguage>>());
      expect(language.failureOrNull, isA<StorageFailure>());
      await repository.dispose();

      final broken = PreferencesRepositoryImpl(
        _FailingReadDatasource(programmingError: true),
      );
      await expectLater(broken.loadLanguage(), throwsStateError);
      await broken.dispose();
    },
  );
}
