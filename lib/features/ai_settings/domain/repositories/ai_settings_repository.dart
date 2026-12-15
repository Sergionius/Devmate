import '../entities/llm_settings.dart';

/// Secure AI provider and search configuration.
abstract interface class AiSettingsRepository {
  Future<LlmSettings> load();
  Future<void> save(LlmSettings settings);
  Future<void> clear();
  Future<String> loadExaKey();
  Future<String> loadBraveKey();
  Future<String> loadTavilyKey();
  Future<String> loadSearchProvider();
  Future<void> saveExaKey(String key);
  Future<void> saveBraveKey(String key);
  Future<void> saveTavilyKey(String key);
  Future<void> saveSearchProvider(String provider);
  LlmPreset? detectPreset(LlmSettings settings);
}
