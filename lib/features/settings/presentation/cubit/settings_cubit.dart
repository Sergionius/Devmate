import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';

import '../../domain/entities/app_preferences.dart';
import '../../domain/repositories/preferences_repository.dart';
import 'settings_state.dart';

/// Application-scoped container for the global user preferences.
///
/// Created once by the composition root for the whole app run; screens and
/// route builders must never dispose or recreate it. Every change applies to
/// the state immediately and is persisted afterwards, so theme and language
/// switch without waiting for storage. Storage failures are logged and do
/// not roll the state back, matching the previous screen-side behavior.
class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(
    this._repository, {
    AppLanguage language = AppLanguage.system,
    AppThemePreference theme = AppThemePreference.dark,
    bool aiDisabled = false,
  }) : super(
         SettingsState(
           language: language,
           theme: theme,
           aiDisabled: aiDisabled,
         ),
       );

  final PreferencesRepository _repository;

  /// Preferences storage behind this cubit; backup export/restore consumers
  /// share the same instance so restored files use the persisted contract.
  PreferencesRepository get repository => _repository;

  /// Reads the saved preferences into the state.
  ///
  /// Reads happen in the historical order: language first (bootstrap needs
  /// it to pick the catalog language), then AI availability, then theme.
  /// Each read falls back to the current value on failure so a broken
  /// storage keeps the defaults instead of crashing startup.
  Future<void> load() async {
    var language = state.language;
    var aiDisabled = state.aiDisabled;
    var theme = state.theme;
    try {
      language = await _repository.loadLanguage();
    } catch (error) {
      debugPrint('SettingsCubit: failed to read saved language: $error');
    }
    try {
      aiDisabled = await _repository.loadAiDisabled();
    } catch (error) {
      debugPrint('SettingsCubit: failed to read AI-disabled setting: $error');
    }
    try {
      theme = await _repository.loadTheme();
    } catch (error) {
      debugPrint('SettingsCubit: failed to read saved theme: $error');
    }
    emit(
      SettingsState(language: language, theme: theme, aiDisabled: aiDisabled),
    );
  }

  Future<void> changeLanguage(AppLanguage language) async {
    if (state.language == language) return;
    emit(state.copyWith(language: language));
    try {
      await _repository.saveLanguage(language);
    } catch (error) {
      debugPrint('SettingsCubit: failed to save language: $error');
    }
  }

  Future<void> changeTheme(AppThemePreference theme) async {
    if (state.theme == theme) return;
    emit(state.copyWith(theme: theme));
    try {
      await _repository.saveTheme(theme);
    } catch (error) {
      debugPrint('SettingsCubit: failed to save theme: $error');
    }
  }

  Future<void> setAiDisabled(bool disabled) async {
    if (state.aiDisabled == disabled) return;
    emit(state.copyWith(aiDisabled: disabled));
    try {
      await _repository.saveAiDisabled(disabled);
    } catch (error) {
      debugPrint('SettingsCubit: failed to save AI-disabled setting: $error');
    }
  }
}
