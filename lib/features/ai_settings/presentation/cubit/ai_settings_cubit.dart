import 'package:bloc/bloc.dart';

import '../../domain/entities/llm_error_kind.dart';
import '../../domain/entities/llm_settings.dart';
import '../../domain/repositories/ai_settings_repository.dart';
import '../../domain/repositories/connection_tester.dart';
import 'ai_settings_state.dart';

/// Ephemeral form values; intentionally not a Cubit state or serializable DTO.
class AiSettingsValues {
  const AiSettingsValues({
    required this.settings,
    required this.exaKey,
    required this.braveKey,
    required this.tavilyKey,
    required this.searchProvider,
  });

  final LlmSettings settings;
  final String exaKey;
  final String braveKey;
  final String tavilyKey;
  final String searchProvider;
}

class AiSettingsCubit extends Cubit<AiSettingsState> {
  AiSettingsCubit(this._repository, this._connectionTester)
    : super(const AiSettingsState());

  final AiSettingsRepository _repository;
  final ConnectionTester _connectionTester;

  Future<AiSettingsValues?> load() async {
    try {
      final settings = await _repository.load();
      final exa = await _repository.loadExaKey();
      final brave = await _repository.loadBraveKey();
      final tavily = await _repository.loadTavilyKey();
      final provider = await _repository.loadSearchProvider();
      if (!isClosed) {
        emit(
          state.copyWith(
            loading: false,
            error: null,
            presetId: _repository.detectPreset(settings)?.id ?? 'custom',
            searchProvider: const {'exa', 'brave', 'tavily'}.contains(provider)
                ? provider
                : 'exa',
          ),
        );
      }
      return AiSettingsValues(
        settings: settings,
        exaKey: exa,
        braveKey: brave,
        tavilyKey: tavily,
        searchProvider: provider,
      );
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(loading: false, error: AiSettingsOperationError.load),
        );
      }
      return null;
    }
  }

  void selectPreset(String id) => emit(state.copyWith(presetId: id));

  void selectSearchProvider(String provider) =>
      emit(state.copyWith(searchProvider: provider));

  Future<bool> save(AiSettingsValues values) async {
    if (state.saving) return false;
    emit(state.copyWith(saving: true, error: null));
    try {
      await _repository.save(values.settings);
      await _repository.saveExaKey(values.exaKey);
      await _repository.saveBraveKey(values.braveKey);
      await _repository.saveTavilyKey(values.tavilyKey);
      await _repository.saveSearchProvider(values.searchProvider);
      if (!isClosed) emit(state.copyWith(saving: false));
      return true;
    } catch (_) {
      if (!isClosed) {
        emit(
          state.copyWith(saving: false, error: AiSettingsOperationError.save),
        );
      }
      return false;
    }
  }

  Future<LlmErrorKind?> testConnection(LlmSettings settings) async {
    emit(state.copyWith(testing: true));
    try {
      return await _connectionTester.testLlm(settings);
    } finally {
      if (!isClosed) emit(state.copyWith(testing: false));
    }
  }

  Future<SearchTestResult> testSearch(AiSettingsValues values) async {
    emit(state.copyWith(testing: true));
    try {
      return await _connectionTester.testSearch(
        exaKey: values.exaKey,
        braveKey: values.braveKey,
        tavilyKey: values.tavilyKey,
        provider: values.searchProvider,
      );
    } finally {
      if (!isClosed) emit(state.copyWith(testing: false));
    }
  }
}
