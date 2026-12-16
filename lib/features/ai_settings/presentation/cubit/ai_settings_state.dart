import 'package:freezed_annotation/freezed_annotation.dart';

import '../../domain/entities/search_configuration.dart';

part 'ai_settings_state.freezed.dart';

/// UI operation status only; credentials must never be stored in this state.
///
/// Fallible commands report expected failures as typed `Result` outcomes to
/// their callers instead of nullable error flags on this state.
@freezed
abstract class AiSettingsState with _$AiSettingsState {
  const factory AiSettingsState({
    @Default(true) bool loading,
    @Default(false) bool saving,
    @Default(false) bool testing,
    @Default('custom') String presetId,
    @Default(SearchProvider.exa) SearchProvider searchProvider,
  }) = _AiSettingsState;
}
