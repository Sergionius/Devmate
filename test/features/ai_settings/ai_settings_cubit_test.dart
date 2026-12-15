import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_error_kind.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/ai_settings/domain/repositories/connection_tester.dart';
import 'package:devmate/features/ai_settings/presentation/cubit/ai_settings_cubit.dart';
import 'package:devmate/features/ai_settings/presentation/cubit/ai_settings_state.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_secure_storage.dart';

class _ConnectionTester implements ConnectionTester {
  @override
  Future<LlmErrorKind?> testLlm(LlmSettings settings) async =>
      LlmErrorKind.keyRejected;

  @override
  Future<SearchTestResult> testSearch({
    required String exaKey,
    required String braveKey,
    required String tavilyKey,
    required String provider,
  }) async => const SearchTestResult(httpStatus: '429');
}

class _FailingRepository extends LlmSettingsRepository {
  @override
  Future<LlmSettings> load() async => throw StateError('storage failure');

  @override
  Future<void> save(LlmSettings settings) async =>
      throw StateError('storage failure');
}

void main() {
  const values = AiSettingsValues(
    settings: LlmSettings(
      baseUrl: 'https://example.test',
      model: 'model',
      apiKey: 'secret-llm',
    ),
    exaKey: 'secret-exa',
    braveKey: 'secret-brave',
    tavilyKey: 'secret-tavily',
    searchProvider: 'tavily',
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
    expect(loaded?.exaKey, 'secret-exa');
    expect(loaded?.braveKey, 'secret-brave');
    expect(loaded?.tavilyKey, 'secret-tavily');
    expect(loaded?.searchProvider, 'tavily');
    expect(
      states.map((state) => state.toString()).join(),
      isNot(contains('secret-')),
    );
    await subscription.cancel();
    await cubit.close();
  });

  test('loads and changes provider selections with safe fallbacks', () async {
    final repo = LlmSettingsRepository(storage: MemorySecureStorage());
    await repo.save(
      const LlmSettings(
        baseUrl: 'https://api.openai.com/v1',
        model: 'test',
        apiKey: 'secret',
      ),
    );
    await repo.saveSearchProvider('unknown');
    final cubit = AiSettingsCubit(repo, _ConnectionTester());
    await cubit.load();
    expect(cubit.state.presetId, 'openai');
    expect(cubit.state.searchProvider, 'exa');
    cubit.selectPreset('groq');
    cubit.selectSearchProvider('brave');
    expect(cubit.state.presetId, 'groq');
    expect(cubit.state.searchProvider, 'brave');
    await cubit.close();
  });

  test('keeps LLM and search connection results independent', () async {
    final cubit = AiSettingsCubit(
      LlmSettingsRepository(storage: MemorySecureStorage()),
      _ConnectionTester(),
    );
    expect(
      await cubit.testConnection(values.settings),
      LlmErrorKind.keyRejected,
    );
    expect((await cubit.testSearch(values)).httpStatus, '429');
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
