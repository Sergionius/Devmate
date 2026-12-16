import 'package:bloc/bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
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

  /// Loads the persisted AI settings and search configuration as ephemeral
  /// form values.
  ///
  /// Expected storage failures return a typed [Failure]; unexpected
  /// programming errors propagate. Credentials stay out of the emitted
  /// state.
  Future<Result<AiSettingsValues>> load() async {
    final settingsResult = await _repository.load();
    if (settingsResult case Failure<LlmSettings>(:final failure)) {
      if (!isClosed) emit(state.copyWith(loading: false));
      return Result.failure(failure);
    }
    final settings = (settingsResult as Success<LlmSettings>).value;

    final searchResult = await _repository.loadSearchConfiguration();
    if (searchResult case Failure<SearchConfiguration>(:final failure)) {
      if (!isClosed) emit(state.copyWith(loading: false));
      return Result.failure(failure);
    }
    final search = (searchResult as Success<SearchConfiguration>).value;

    if (!isClosed) {
      emit(
        state.copyWith(
          loading: false,
          presetId: _repository.detectPreset(settings)?.id ?? 'custom',
          searchProvider: search.provider,
        ),
      );
    }
    return Result.success(AiSettingsValues(settings: settings, search: search));
  }

  void selectPreset(String id) => emit(state.copyWith(presetId: id));

  void selectSearchProvider(SearchProvider provider) =>
      emit(state.copyWith(searchProvider: provider));

  /// Saves the settings and search configuration.
  ///
  /// Expected storage failures return a typed [Failure]; unexpected
  /// programming errors propagate. An overlapping save request is rejected
  /// with a [CancellationFailure] without disturbing the in-flight attempt.
  Future<Result<void>> save(AiSettingsValues values) async {
    if (state.saving) {
      return const Result.failure(
        CancellationFailure(message: 'AI settings save already in progress'),
      );
    }
    emit(state.copyWith(saving: true));
    final settingsResult = await _repository.save(values.settings);
    if (settingsResult case Failure<void>(:final failure)) {
      if (!isClosed) emit(state.copyWith(saving: false));
      return Result.failure(failure);
    }
    final searchResult = await _repository.saveSearchConfiguration(
      values.search,
    );
    if (searchResult case Failure<void>(:final failure)) {
      if (!isClosed) emit(state.copyWith(saving: false));
      return Result.failure(failure);
    }
    if (!isClosed) emit(state.copyWith(saving: false));
    return Result.voidSuccess();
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
