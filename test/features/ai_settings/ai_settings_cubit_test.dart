import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_error_kind.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/ai_settings/domain/entities/search_configuration.dart';
import 'package:devmate/features/ai_settings/domain/repositories/connection_tester.dart';
import 'package:devmate/features/ai_settings/presentation/cubit/ai_settings_cubit.dart';
import 'package:devmate/features/ai_settings/presentation/cubit/ai_settings_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_secure_storage.dart';

class _ConnectionTester implements ConnectionTester {
  @override
  Future<Result<LlmErrorKind?>> testLlm(LlmSettings settings) async =>
      const Result.success(LlmErrorKind.keyRejected);

  @override
  Future<Result<SearchTestResult>> testSearch(
    SearchConfiguration settings,
  ) async => const Result.success(SearchTestResult(httpStatus: '429'));
}

class _FailingRepository extends LlmSettingsRepository {
  @override
  Future<Result<LlmSettings>> load() async =>
      const Result.failure(StorageFailure.read());

  @override
  Future<Result<void>> save(LlmSettings settings) async =>
      const Result.failure(StorageFailure.write());
}

void main() {
  const values = AiSettingsValues(
    settings: LlmSettings(
      baseUrl: 'https://example.test',
      model: 'model',
      apiKey: 'secret-llm',
    ),
    search: SearchConfiguration(
      provider: SearchProvider.tavily,
      exaKey: 'secret-exa',
      braveKey: 'secret-brave',
      tavilyKey: 'secret-tavily',
    ),
  );

  test('saves and reloads settings without secrets in state', () async {
    final storage = MemorySecureStorage();
    final cubit = AiSettingsCubit(
      LlmSettingsRepository(storage: storage),
      _ConnectionTester(),
    );
    final states = <AiSettingsState>[];
    final subscription = cubit.stream.listen(states.add);
    expect(await cubit.save(values), isTrue);
    final loaded = await cubit.load();
    expect(loaded?.settings.apiKey, 'secret-llm');
    expect(loaded?.search.exaKey, 'secret-exa');
    expect(loaded?.search.braveKey, 'secret-brave');
    expect(loaded?.search.tavilyKey, 'secret-tavily');
    expect(loaded?.search.provider, SearchProvider.tavily);
    expect(
      states.map((state) => state.toString()).join(),
      isNot(contains('secret-')),
    );
    await subscription.cancel();
    await cubit.close();
  });

  test('loads and changes provider selections with safe fallbacks', () async {
    final storage = MemorySecureStorage()
      ..values['search.provider'] = 'unknown';
    final repo = LlmSettingsRepository(storage: storage);
    await repo.save(
      const LlmSettings(
        baseUrl: 'https://api.openai.com/v1',
        model: 'test',
        apiKey: 'secret',
      ),
    );
    final cubit = AiSettingsCubit(repo, _ConnectionTester());
    await cubit.load();
    expect(cubit.state.presetId, 'openai');
    expect(cubit.state.searchProvider, SearchProvider.exa);
    cubit.selectPreset('groq');
    cubit.selectSearchProvider(SearchProvider.brave);
    expect(cubit.state.presetId, 'groq');
    expect(cubit.state.searchProvider, SearchProvider.brave);
    await cubit.close();
  });

  test('keeps LLM and web search connection results independent', () async {
    final cubit = AiSettingsCubit(
      LlmSettingsRepository(storage: MemorySecureStorage()),
      _ConnectionTester(),
    );
    expect(
      (await cubit.testConnection(values.settings)).valueOrNull,
      LlmErrorKind.keyRejected,
    );
    expect(
      (await cubit.testSearch(values.search)).valueOrNull!.httpStatus,
      '429',
    );
    expect(cubit.state.testing, isFalse);
    await cubit.close();
  });

  test('reports storage failures without exposing their details', () async {
    final cubit = AiSettingsCubit(_FailingRepository(), _ConnectionTester());
    expect(await cubit.load(), isNull);
    expect(cubit.state.error, AiSettingsOperationError.load);
    expect(await cubit.save(values), isFalse);
    expect(cubit.state.error, AiSettingsOperationError.save);
    expect(cubit.state.toString(), isNot(contains('secret')));
    await cubit.close();
  });
}
