import 'dart:convert';

import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/backup/data/repositories/backup_codec_impl.dart';
import 'package:devmate/features/backup/domain/entities/backup_document.dart';
import 'package:devmate/features/backup/domain/entities/backup_failure.dart';
import 'package:devmate/features/backup/domain/usecases/backup_coordinator.dart';
import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_codec_impl.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/catalog_snapshot.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_archive.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:devmate/features/settings/domain/entities/app_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_progress_repository.dart';
import '../../support/memory_secure_storage.dart';

class _FailOnSecondTopicSave implements UserTopicsDataSource {
  int _saves = 0;

  @override
  Future<List<Map<String, dynamic>>> load() async => [];

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    if (++_saves == 2) throw Exception('Storage unavailable');
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async => {};

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async {}

  @override
  Future<Map<String, dynamic>> loadOverrides() async => {};

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async {}
}

class _FailDuringReset implements UserTopicsDataSource {
  bool overridesCleared = false;
  int _writes = 0;

  @override
  Future<List<Map<String, dynamic>>> load() async => [];

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    _writes++;
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async => {};

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async {
    if (++_writes == 2) throw Exception('Storage unavailable');
  }

  @override
  Future<Map<String, dynamic>> loadOverrides() async => {};

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async {
    _writes++;
    overridesCleared = true;
  }
}

class _History implements ChatHistoryAccess {
  List<ChatArchiveSnapshot> records = [];
  int imports = 0;
  bool? lastMerge;

  @override
  Future<Result<List<ChatArchiveSnapshot>>> export() async =>
      Result.success(records);

  @override
  Future<Result<void>> import(
    List<ChatArchiveSnapshot> chats, {
    required bool merge,
  }) async {
    imports++;
    lastMerge = merge;
    records = chats;
    return Result.voidSuccess();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late CatalogRepositoryImpl catalog;
  late FakeProgressRepository progress;
  late LlmSettingsRepository ai;
  late _History history;
  late BackupCoordinator repository;

  setUp(() async {
    catalog = CatalogRepositoryImpl(baseTopics: []);
    progress = FakeProgressRepository();
    ai = LlmSettingsRepository(storage: MemorySecureStorage());
    await ai.save(
      const LlmSettings(
        baseUrl: 'https://example.test',
        model: 'model',
        apiKey: 'secret-key',
      ),
    );
    history = _History();
    repository = BackupCoordinator(
      codec: const BackupCodecImpl(catalogCodec: CatalogCodecImpl()),
      catalog: catalog,
      catalogCodec: const CatalogCodecImpl(),
      progress: progress,
      aiSettings: ai,
      chatHistory: history,
    );
  });

  T requireResult<T>(Result<T> result) {
    if (result.failureOrNull case final failure?) {
      throw StateError('Expected success, got $failure');
    }
    return result.valueOrNull as T;
  }

  BackupDocument parseBackup(String source) =>
      requireResult(repository.parseBackup(source));

  String backup({String chats = ''}) =>
      '{"format":"devmate-backup","version":1,'
      '"catalog":{"version":1,"topics":[]},"progress":{"scores":{}}$chats}';

  test('preference backups distinguish omitted, empty, and valid settings', () {
    final omitted = parseBackup(backup());
    final empty = parseBackup(
      backup().replaceFirst('"progress"', '"preferences":{},"progress"'),
    );
    final partial = parseBackup(
      backup().replaceFirst(
        '"progress"',
        '"preferences":{"theme":"sepia","language":42,'
            '"aiDisabled":true},"progress"',
      ),
    );

    expect(omitted.preferences, isNull);
    expect(empty.preferences, const AppPreferencesBackup());
    expect(partial.preferences, const AppPreferencesBackup(aiDisabled: true));
    final encoded = requireResult(
      const BackupCodecImpl(catalogCodec: CatalogCodecImpl()).encode(
        BackupDocument(
          catalog: CatalogSnapshot([]),
          scores: const {},
          preferences: const AppPreferencesBackup(),
        ),
      ),
    );
    expect((jsonDecode(encoded) as Map).containsKey('preferences'), isTrue);
    final explicitSystem = requireResult(
      const BackupCodecImpl(catalogCodec: CatalogCodecImpl()).encode(
        BackupDocument(
          catalog: CatalogSnapshot([]),
          scores: const {},
          preferences: const AppPreferencesBackup(language: AppLanguage.system),
        ),
      ),
    );
    expect(
      parseBackup(explicitSystem).preferences?.language,
      AppLanguage.system,
    );
  });

  test('missing history preserves it; empty history replaces it', () async {
    await repository.restoreBackup(parseBackup(backup()), merge: false);
    expect(history.imports, 0);
    await repository.restoreBackup(
      parseBackup(backup(chats: ',"chats":[]')),
      merge: false,
    );
    expect(history.imports, 1);
    expect(history.lastMerge, isFalse);
    expect(history.records, isEmpty);
  });

  test(
    'AI settings round-trip without exporting or replacing credentials',
    () async {
      final output = requireResult(
        await repository.createBackup(
          includeChats: false,
          now: DateTime.utc(2025),
        ),
      );
      final encoded = jsonDecode(output) as Map<String, dynamic>;
      expect(encoded['ai'], {
        'baseUrl': 'https://example.test',
        'model': 'model',
      });
      expect(output, isNot(contains('secret-key')));

      final document = parseBackup(output);
      expect(document.ai?.baseUrl, 'https://example.test');
      expect(document.ai?.model, 'model');
      await ai.save(
        const LlmSettings(
          baseUrl: 'https://current.test',
          model: 'current-model',
          apiKey: 'current-secret',
        ),
      );

      expect(
        (await repository.restoreBackup(document, merge: false)).isSuccess,
        isTrue,
      );
      final restored = requireResult(await ai.load());
      expect(restored.baseUrl, 'https://example.test');
      expect(restored.model, 'model');
      expect(restored.apiKey, 'current-secret');
    },
  );

  test('backup excludes API keys and provider diagnostic details', () async {
    history.records = [
      ChatArchiveSnapshot(
        chat: ChatSummary(
          id: '1',
          title: 'Saved',
          updatedAt: DateTime.utc(2025),
        ),
        messages: const [
          ChatMessage(
            role: ChatMessageRole.assistant,
            text: 'answer',
            errorDetail: 'secret-detail',
          ),
        ],
      ),
    ];
    final output = requireResult(
      await repository.createBackup(
        includeChats: true,
        now: DateTime.utc(2025),
      ),
    );
    expect(output, isNot(contains('secret-key')));
    expect(output, isNot(contains('secret-detail')));
    final decoded = jsonDecode(output) as Map<String, dynamic>;
    expect(decoded['version'], 1);
    expect((decoded['chats'] as List).single['messages'], hasLength(1));
  });

  test('restore loads progress before changing the catalog', () async {
    progress.failLoad = true;
    const source =
        '{"format":"devmate-backup","version":1,'
        '"catalog":{"version":1,"topics":[{"id":"topic-1",'
        '"title":"Restored","description":"","questions":[]}]},'
        '"progress":{"scores":{}}}';

    await expectLater(
      repository.restoreBackup(parseBackup(source), merge: false),
      completion(isA<Failure<void>>()),
    );
    expect(catalog.topicById('topic-1'), isNull);
  });

  test(
    'backup creation deliberately reloads progress after initialization',
    () async {
      progress.stored = {'q1': 5};
      expect(
        (await repository.createBackup(
          includeChats: false,
          now: DateTime.utc(2025),
        )).isSuccess,
        isTrue,
      );
      expect(progress.loadCalls, 1);

      // Scores persisted after initialization appear in the next backup
      // through a deliberate fresh read, not the cached initialization.
      progress.stored = {'q1': 10};
      final output = requireResult(
        await repository.createBackup(
          includeChats: false,
          now: DateTime.utc(2025),
        ),
      );
      expect((jsonDecode(output)['progress'] as Map)['scores'], {'q1': 10});
      expect(progress.loadCalls, 2);
    },
  );

  test(
    'failed progress restore reports that data may already have changed',
    () async {
      progress.failSave = true;
      const source =
          '{"format":"devmate-backup","version":1,'
          '"catalog":{"version":1,"topics":[{"id":"topic-1",'
          '"title":"Restored","description":"","questions":[]}]},'
          '"progress":{"scores":{}}}';
      final document = parseBackup(source);
      final result = await repository.restoreBackup(document, merge: false);
      expect(result.failureOrNull, const BackupFailure.partialRestore());
      expect(catalog.topicById('topic-1')?.title, 'Restored');
    },
  );

  test('invalid backup parsing returns a typed validation failure', () {
    final result = repository.parseBackup('{not json');
    expect(result.failureOrNull, const BackupFailure.invalidDocument());
  });

  test(
    'replacing question import reports a partial restore on later failure',
    () async {
      progress.failSave = true;
      const source =
          '{"version":1,"topics":[{"id":"source-id","title":"Added",'
          '"description":"","questions":[]}]}';

      final result = await repository.importQuestions(source, replace: true);

      expect(result.failureOrNull, const BackupFailure.partialRestore());
      expect(catalog.topics, hasLength(1));
      expect(catalog.topics.single.title, 'Added');
    },
  );

  test(
    'merge question import reports partial catalog persistence failures',
    () async {
      final failingCatalog = CatalogRepositoryImpl(
        userTopicsRepository: _FailOnSecondTopicSave(),
        baseTopics: [],
      );
      expect((await failingCatalog.loadSnapshot()).isSuccess, isTrue);
      final coordinator = BackupCoordinator(
        codec: const BackupCodecImpl(catalogCodec: CatalogCodecImpl()),
        catalog: failingCatalog,
        catalogCodec: const CatalogCodecImpl(),
        progress: progress,
        aiSettings: ai,
        chatHistory: history,
      );
      const source =
          '{"version":1,"topics":[{"id":"a","title":"First",'
          '"description":"","questions":[]},{"id":"b","title":"Second",'
          '"description":"","questions":[]}]}';

      final result = await coordinator.importQuestions(source, replace: false);

      expect(result.failureOrNull, const BackupFailure.partialRestore());
      expect(failingCatalog.topics, hasLength(1));
      expect(failingCatalog.topics.single.title, 'First');
      await failingCatalog.dispose();
    },
  );

  test('merge backup reports partial catalog persistence failures', () async {
    final failingCatalog = CatalogRepositoryImpl(
      userTopicsRepository: _FailOnSecondTopicSave(),
      baseTopics: [],
    );
    expect((await failingCatalog.loadSnapshot()).isSuccess, isTrue);
    final coordinator = BackupCoordinator(
      codec: const BackupCodecImpl(catalogCodec: CatalogCodecImpl()),
      catalog: failingCatalog,
      catalogCodec: const CatalogCodecImpl(),
      progress: progress,
      aiSettings: ai,
      chatHistory: history,
    );
    const source =
        '{"format":"devmate-backup","version":1,"catalog":{"version":1,'
        '"topics":[{"id":"a","title":"First","description":"",'
        '"questions":[]},{"id":"b","title":"Second","description":"",'
        '"questions":[]}]},"progress":{"scores":{}}}';

    final result = await coordinator.restoreBackup(
      requireResult(coordinator.parseBackup(source)),
      merge: true,
    );

    expect(result.failureOrNull, const BackupFailure.partialRestore());
    expect(failingCatalog.topics, hasLength(1));
    expect(failingCatalog.topics.single.title, 'First');
    await failingCatalog.dispose();
  });

  test(
    'reset all reports partial storage failures from catalog reset',
    () async {
      final storage = _FailDuringReset();
      final failingCatalog = CatalogRepositoryImpl(
        userTopicsRepository: storage,
        baseTopics: [],
      );
      expect((await failingCatalog.loadSnapshot()).isSuccess, isTrue);
      final coordinator = BackupCoordinator(
        codec: const BackupCodecImpl(catalogCodec: CatalogCodecImpl()),
        catalog: failingCatalog,
        catalogCodec: const CatalogCodecImpl(),
        progress: progress,
        aiSettings: ai,
        chatHistory: history,
      );

      final result = await coordinator.resetAll();

      expect(result.failureOrNull, const BackupFailure.partialRestore());
      expect(storage.overridesCleared, isTrue);
      await failingCatalog.dispose();
    },
  );

  test('reset all reports a partial restore if progress reset fails', () async {
    progress.failSave = true;

    final result = await repository.resetAll();

    expect(result.failureOrNull, const BackupFailure.partialRestore());
  });
}
