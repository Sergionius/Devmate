import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

import '../../domain/entities/llm_settings.dart';
import '../../domain/repositories/ai_settings_repository.dart';
import '../datasources/secure_storage_factory.dart';

@LazySingleton(as: AiSettingsRepository)
class LlmSettingsRepository implements AiSettingsRepository {
  LlmSettingsRepository({FlutterSecureStorage? storage})
    // On macOS, the Data Protection Keychain requires Keychain Sharing and
    // provisioning. Use the standard (file-based) Keychain instead so API keys
    // persist locally without entitlements for keychain-access-groups.
    : _storage = storage ?? createSecureStorage();

  static const _baseUrlKey = 'llm.baseUrl';
  static const _modelKey = 'llm.model';
  static const _apiKeyKey = 'llm.apiKey';
  static const _exaKeyKey = 'search.exaApiKey';
  static const _braveKeyKey = 'search.braveApiKey';
  static const _tavilyKeyKey = 'search.tavilyApiKey';
  static const _searchProviderKey = 'search.provider';

  static const exaBuildDefault = String.fromEnvironment('EXA_API_KEY');
  static const braveBuildDefault = String.fromEnvironment('BRAVE_API_KEY');
  static const tavilyBuildDefault = String.fromEnvironment('TAVILY_API_KEY');
  static const searchProviderDefault = String.fromEnvironment(
    'SEARCH_PROVIDER',
    defaultValue: 'exa',
  );

  @override
  Future<String> loadExaKey() async {
    final saved = await _storage.read(key: _exaKeyKey);
    debugPrint(
      'Exa key source: ${saved == null ? 'build default' : 'device storage'}; '
      'configured: ${(saved ?? exaBuildDefault).trim().isNotEmpty}; '
      'matches build default: ${saved == null || saved == exaBuildDefault}',
    );
    return saved ?? exaBuildDefault;
  }

  @override
  Future<String> loadBraveKey() async =>
      await _storage.read(key: _braveKeyKey) ?? braveBuildDefault;
  @override
  Future<String> loadTavilyKey() async =>
      await _storage.read(key: _tavilyKeyKey) ?? tavilyBuildDefault;
  @override
  Future<String> loadSearchProvider() async {
    final selected = await _storage.read(key: _searchProviderKey);
    final provider = selected ?? searchProviderDefault;
    debugPrint(
      'Search provider: $provider (${selected == null ? 'build default' : 'device storage'})',
    );
    return provider;
  }

  @override
  Future<void> saveExaKey(String key) =>
      _storage.write(key: _exaKeyKey, value: key.trim());
  @override
  Future<void> saveBraveKey(String key) =>
      _storage.write(key: _braveKeyKey, value: key.trim());
  @override
  Future<void> saveTavilyKey(String key) =>
      _storage.write(key: _tavilyKeyKey, value: key.trim());
  @override
  Future<void> saveSearchProvider(String provider) =>
      _storage.write(key: _searchProviderKey, value: provider);
  static const _legacyAuthModeKey = 'llm.authMode';
  static const _legacyCodexTokenKey = 'codex.auth';
  final FlutterSecureStorage _storage;

  static LlmSettings get buildDefaults => const LlmSettings(
    baseUrl: String.fromEnvironment('LLM_BASE_URL'),
    model: String.fromEnvironment('LLM_MODEL'),
    apiKey: String.fromEnvironment('LLM_API_KEY'),
  );

  @override
  LlmPreset? detectPreset(LlmSettings settings) {
    for (final preset in llmPresets) {
      if (preset.id != 'custom' && preset.baseUrl == settings.baseUrl.trim()) {
        return preset;
      }
    }
    return presetById('custom');
  }

  @override
  Future<LlmSettings> load() async {
    final baseUrl = await _storage.read(key: _baseUrlKey);
    final model = await _storage.read(key: _modelKey);
    final apiKey = await _storage.read(key: _apiKeyKey);
    final legacyMode = await _storage.read(key: _legacyAuthModeKey);
    // Remove old device-code credentials, including installations that later
    // switched back to an API-key provider.
    await _storage.delete(key: _legacyCodexTokenKey);
    if (legacyMode == 'codexDeviceCode') {
      await clear();
      return const LlmSettings(baseUrl: '', model: '', apiKey: '');
    }
    if (legacyMode != null) await _storage.delete(key: _legacyAuthModeKey);
    final defaults = buildDefaults;
    return LlmSettings(
      baseUrl: baseUrl ?? defaults.baseUrl,
      model: model ?? defaults.model,
      apiKey: apiKey ?? defaults.apiKey,
    );
  }

  @override
  Future<void> save(LlmSettings settings) async {
    await _storage.write(key: _baseUrlKey, value: settings.baseUrl.trim());
    await _storage.write(key: _modelKey, value: settings.model.trim());
    await _storage.write(key: _apiKeyKey, value: settings.apiKey.trim());
  }

  @override
  Future<void> clear() async {
    // Explicit empty values must override debug defaults after a reset.
    await _storage.write(key: _baseUrlKey, value: '');
    await _storage.write(key: _modelKey, value: '');
    await _storage.write(key: _apiKeyKey, value: '');
    await _storage.write(key: _exaKeyKey, value: '');
    await _storage.write(key: _braveKeyKey, value: '');
    await _storage.write(key: _tavilyKeyKey, value: '');
    await _storage.delete(key: _searchProviderKey);
    await _storage.delete(key: _legacyAuthModeKey);
    await _storage.delete(key: _legacyCodexTokenKey);
  }
}
