import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../domain/entities/llm_settings.dart';
import '../../domain/entities/search_configuration.dart';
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
  Future<Result<LlmSettings>> load() async {
    try {
      final baseUrl = await _storage.read(key: _baseUrlKey);
      final model = await _storage.read(key: _modelKey);
      final apiKey = await _storage.read(key: _apiKeyKey);
      final legacyMode = await _storage.read(key: _legacyAuthModeKey);
      await _storage.delete(key: _legacyCodexTokenKey);
      if (legacyMode == 'codexDeviceCode') {
        final cleared = await clear();
        if (cleared.isFailure) return Result.failure(cleared.failureOrNull!);
        return const Result.success(
          LlmSettings(baseUrl: '', model: '', apiKey: ''),
        );
      }
      if (legacyMode != null) await _storage.delete(key: _legacyAuthModeKey);
      final defaults = buildDefaults;
      return Result.success(
        LlmSettings(
          baseUrl: baseUrl ?? defaults.baseUrl,
          model: model ?? defaults.model,
          apiKey: apiKey ?? defaults.apiKey,
        ),
      );
    } on Exception {
      return const Result.failure(StorageFailure.read());
    }
  }

  @override
  Future<Result<SearchConfiguration>> loadSearchConfiguration() async {
    try {
      final selected = await _storage.read(key: _searchProviderKey);
      final provider =
          SearchProvider.parse(selected ?? searchProviderDefault) ??
          SearchProvider.exa;
      final exa = await _storage.read(key: _exaKeyKey);
      final brave = await _storage.read(key: _braveKeyKey);
      final tavily = await _storage.read(key: _tavilyKeyKey);
      debugPrint(
        'Search configuration loaded: provider=${provider.id}, '
        'keyConfigured=${switch (provider) {
          SearchProvider.exa => (exa ?? exaBuildDefault).trim().isNotEmpty,
          SearchProvider.brave => (brave ?? braveBuildDefault).trim().isNotEmpty,
          SearchProvider.tavily => (tavily ?? tavilyBuildDefault).trim().isNotEmpty,
        }}',
      );
      return Result.success(
        SearchConfiguration(
          provider: provider,
          exaKey: exa ?? exaBuildDefault,
          braveKey: brave ?? braveBuildDefault,
          tavilyKey: tavily ?? tavilyBuildDefault,
        ),
      );
    } on Exception {
      return const Result.failure(StorageFailure.read());
    }
  }

  @override
  Future<Result<void>> save(LlmSettings settings) async {
    try {
      await _storage.write(key: _baseUrlKey, value: settings.baseUrl.trim());
      await _storage.write(key: _modelKey, value: settings.model.trim());
      await _storage.write(key: _apiKeyKey, value: settings.apiKey.trim());
      return Result.voidSuccess();
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
  }

  @override
  Future<Result<void>> saveSearchConfiguration(
    SearchConfiguration settings,
  ) async {
    try {
      await _storage.write(key: _exaKeyKey, value: settings.exaKey.trim());
      await _storage.write(key: _braveKeyKey, value: settings.braveKey.trim());
      await _storage.write(
        key: _tavilyKeyKey,
        value: settings.tavilyKey.trim(),
      );
      await _storage.write(
        key: _searchProviderKey,
        value: settings.provider.id,
      );
      return Result.voidSuccess();
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
  }

  @override
  Future<Result<void>> clear() async {
    try {
      // Explicit empty values override build-time defaults after reset.
      await _storage.write(key: _baseUrlKey, value: '');
      await _storage.write(key: _modelKey, value: '');
      await _storage.write(key: _apiKeyKey, value: '');
      await _storage.write(key: _exaKeyKey, value: '');
      await _storage.write(key: _braveKeyKey, value: '');
      await _storage.write(key: _tavilyKeyKey, value: '');
      await _storage.delete(key: _searchProviderKey);
      await _storage.delete(key: _legacyAuthModeKey);
      await _storage.delete(key: _legacyCodexTokenKey);
      return Result.voidSuccess();
    } on Exception {
      return const Result.failure(StorageFailure.write());
    }
  }
}
