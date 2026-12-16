import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/app_preferences.dart';
import '../../domain/repositories/preferences_repository.dart';
import 'settings_state.dart';

Future<void> disposeSettingsCubit(SettingsCubit cubit) => cubit.close();

/// Application-scoped container for the global user preferences.
@LazySingleton(dispose: disposeSettingsCubit)
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(
    this._repository, {
    @ignoreParam AppLanguage? language,
    @ignoreParam AppThemePreference? theme,
    @ignoreParam bool? aiDisabled,
  }) : super(
         SettingsState(
           language: language ?? _repository.snapshot.language,
           theme: theme ?? _repository.snapshot.theme,
           aiDisabled: aiDisabled ?? _repository.snapshot.aiDisabled,
         ),
       ) {
    _subscription = _repository.changes.listen(_applyPreferences);
  }

  final PreferencesRepository _repository;
  late final StreamSubscription<AppPreferences> _subscription;

  /// Whether this cubit is observing [repository] for restored snapshots.
  bool isBoundTo(PreferencesRepository repository) =>
      identical(_repository, repository);

  /// Reads each saved preference independently so one broken key does not
  /// prevent the remaining settings from loading.
  Future<void> load() async {
    final language = await _repository.loadLanguage();
    final aiDisabled = await _repository.loadAiDisabled();
    final theme = await _repository.loadTheme();
    emit(
      SettingsState(
        language: language.valueOrNull ?? state.language,
        theme: theme.valueOrNull ?? state.theme,
        aiDisabled: aiDisabled.valueOrNull ?? state.aiDisabled,
      ),
    );
    _logFailure('load language', language);
    _logFailure('load AI availability', aiDisabled);
    _logFailure('load theme', theme);
  }

  Future<void> changeLanguage(AppLanguage language) async {
    if (state.language == language) return;
    emit(state.copyWith(language: language));
    _logFailure('save language', await _repository.saveLanguage(language));
  }

  Future<void> changeTheme(AppThemePreference theme) async {
    if (state.theme == theme) return;
    emit(state.copyWith(theme: theme));
    _logFailure('save theme', await _repository.saveTheme(theme));
  }

  Future<void> setAiDisabled(bool disabled) async {
    if (state.aiDisabled == disabled) return;
    emit(state.copyWith(aiDisabled: disabled));
    _logFailure(
      'save AI availability',
      await _repository.saveAiDisabled(disabled),
    );
  }

  void _applyPreferences(AppPreferences preferences) {
    if (!isClosed) emit(SettingsState.fromPreferences(preferences));
  }

  void _logFailure<T>(String operation, Result<T> result) {
    final failure = result.failureOrNull;
    if (failure != null) {
      debugPrint('SettingsCubit: failed to $operation (${failure.code})');
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    await super.close();
  }
}
