import 'dart:convert';

import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/backup/data/repositories/backup_codec_impl.dart';
import 'package:devmate/features/backup/domain/entities/backup_document.dart';
import 'package:devmate/features/backup/domain/repositories/backup_repository.dart';
import 'package:devmate/features/backup/domain/usecases/backup_coordinator.dart';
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

  String backup({String chats = ''}) =>
      '{"format":"devmate-backup","version":1,'
      '"catalog":{"version":1,"topics":[]},"progress":{"scores":{}}$chats}';

  test('preference backups distinguish omitted, empty, and valid settings', () {
    final omitted = repository.parseBackup(backup());
    final empty = repository.parseBackup(
      backup().replaceFirst('"progress"', '"preferences":{},"progress"'),
    );
    final partial = repository.parseBackup(
      backup().replaceFirst(
        '"progress"',
        '"preferences":{"theme":"sepia","language":42,'
            '"aiDisabled":true},"progress"',
      ),
    );

    expect(omitted.preferences, isNull);
    expect(empty.preferences, const AppPreferencesBackup());
    expect(partial.preferences, const AppPreferencesBackup(aiDisabled: true));
    final encoded = const BackupCodecImpl(catalogCodec: CatalogCodecImpl())
        .encode(
          BackupDocument(
            catalog: CatalogSnapshot([]),
            scores: const {},
            preferences: const AppPreferencesBackup(),
          ),
        );
    expect((jsonDecode(encoded) as Map).containsKey('preferences'), isTrue);
    final explicitSystem =
        const BackupCodecImpl(catalogCodec: CatalogCodecImpl()).encode(
          BackupDocument(
            catalog: CatalogSnapshot([]),
            scores: const {},
            preferences: const AppPreferencesBackup(
              language: AppLanguage.system,
            ),
          ),
        );
    expect(
      repository.parseBackup(explicitSystem).preferences?.language,
      AppLanguage.system,
    );
  });

  test('missing history preserves it; empty history replaces it', () async {
    await repository.restoreBackup(
      repository.parseBackup(backup()),
      merge: false,
    );
    expect(history.imports, 0);
    await repository.restoreBackup(
      repository.parseBackup(backup(chats: ',"chats":[]')),
      merge: false,
    );
    expect(history.imports, 1);
    expect(history.lastMerge, isFalse);
    expect(history.records, isEmpty);
  });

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
    final output = await repository.createBackup(
      includeChats: true,
      now: DateTime.utc(2025),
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
      repository.restoreBackup(repository.parseBackup(source), merge: false),
      throwsA(isA<BackupRestoreException>()),
    );
    expect(catalog.topicById('topic-1'), isNull);
  });

  test(
    'failed progress restore reports that data may already have changed',
    () async {
      progress.failSave = true;
      const source =
          '{"format":"devmate-backup","version":1,'
          '"catalog":{"version":1,"topics":[{"id":"topic-1",'
          '"title":"Restored","description":"","questions":[]}]},'
          '"progress":{"scores":{}}}';
      final document = repository.parseBackup(source);
      await expectLater(
        repository.restoreBackup(document, merge: false),
        throwsA(isA<BackupRestoreException>()),
      );
      expect(catalog.topicById('topic-1')?.title, 'Restored');
    },
  );
}
