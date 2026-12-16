import '../../../../core/result/result.dart';
import '../entities/llm_settings.dart';
import '../entities/search_configuration.dart';

/// Secure AI provider and search configuration.
abstract interface class AiSettingsRepository {
  Future<Result<LlmSettings>> load();
  Future<Result<void>> save(LlmSettings settings);
  Future<Result<SearchConfiguration>> loadSearchConfiguration();
  Future<Result<void>> saveSearchConfiguration(SearchConfiguration settings);
  Future<Result<void>> clear();
  LlmPreset? detectPreset(LlmSettings settings);
}
