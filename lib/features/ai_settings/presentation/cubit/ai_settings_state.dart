import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/search_configuration.dart';

part 'ai_settings_state.freezed.dart';

enum AiSettingsOperationError { load, save }

/// UI operation status only; credentials must never be stored in this state.
@freezed
abstract class AiSettingsState with _$AiSettingsState {
  const factory AiSettingsState({
    @Default(true) bool loading,
    @Default(false) bool saving,
    @Default(false) bool testing,
    @Default('custom') String presetId,
    @Default(SearchProvider.exa) SearchProvider searchProvider,
    AiSettingsOperationError? error,
  }) = _AiSettingsState;
}
