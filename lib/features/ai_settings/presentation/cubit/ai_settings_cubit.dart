import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/result/result.dart';
import '../../domain/entities/llm_error_kind.dart';
import '../../domain/entities/llm_settings.dart';
import '../../domain/entities/search_configuration.dart';
import '../../domain/repositories/ai_settings_repository.dart';
import '../../domain/repositories/connection_tester.dart';
import 'ai_settings_state.dart';

/// Ephemeral form values; intentionally not a Cubit state or serializable DTO.
class AiSettingsValues {
  const AiSettingsValues({required this.settings, required this.search});

  final LlmSettings settings;
  final SearchConfiguration search;
}

@injectable
class AiSettingsCubit extends Cubit<AiSettingsState> {
  AiSettingsCubit(this._repository, this._connectionTester)
    : super(const AiSettingsState());

  final AiSettingsRepository _repository;
  final ConnectionTester _connectionTester;

  Future<AiSettingsValues?> load() async {
    try {
      final settingsResult = await _repository.load();
      if (settingsResult case Failure<LlmSettings>()) {
        throw settingsResult.failureOrNull!;
      }
      final settings = (settingsResult as Success<LlmSettings>).value;
      final searchResult = await _repository.loadSearchConfiguration();
      if (searchResult case Failure<SearchConfiguration>()) {
        throw searchResult.failureOrNull!;
      }
      final search = (searchResult as Success<SearchConfiguration>).value;
      if (!isClosed) {
        emit(
          state.copyWith(
            loading: false,
            error: null,
            presetId: _repository.detectPreset(settings)?.id ?? 'custom',
            searchProvider: search.provider,
          ),
        );
      }
      return AiSettingsValues(settings: settings, search: search);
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

  void selectSearchProvider(SearchProvider provider) =>
      emit(state.copyWith(searchProvider: provider));

  Future<bool> save(AiSettingsValues values) async {
    if (state.saving) return false;
    emit(state.copyWith(saving: true, error: null));
    try {
      final settingsResult = await _repository.save(values.settings);
      if (settingsResult.isFailure) throw settingsResult.failureOrNull!;
      final searchResult = await _repository.saveSearchConfiguration(
        values.search,
      );
      if (searchResult.isFailure) throw searchResult.failureOrNull!;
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

  Future<Result<LlmErrorKind?>> testConnection(LlmSettings settings) async {
    emit(state.copyWith(testing: true));
    try {
      return await _connectionTester.testLlm(settings);
    } finally {
      if (!isClosed) emit(state.copyWith(testing: false));
    }
  }

  Future<Result<SearchTestResult>> testSearch(
    SearchConfiguration settings,
  ) async {
    emit(state.copyWith(testing: true));
    try {
      return await _connectionTester.testSearch(settings);
    } finally {
      if (!isClosed) emit(state.copyWith(testing: false));
    }
  }
}
