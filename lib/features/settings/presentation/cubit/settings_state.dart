import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/app_preferences.dart';

part 'settings_state.freezed.dart';

/// Immutable snapshot of the global user preferences.
///
/// Defaults mirror the historical behavior: dark theme, system language,
/// AI functionality enabled.
@freezed
abstract class SettingsState with _$SettingsState {
  const factory SettingsState({
    @Default(AppThemePreference.dark) AppThemePreference theme,
    @Default(AppLanguage.system) AppLanguage language,
    @Default(false) bool aiDisabled,
  }) = _SettingsState;

  factory SettingsState.fromPreferences(AppPreferences preferences) =>
      SettingsState(
        language: preferences.language,
        theme: preferences.theme,
        aiDisabled: preferences.aiDisabled,
      );
}
