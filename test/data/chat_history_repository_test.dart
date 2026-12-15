import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_error_kind.dart';
import 'package:devmate/features/backup/data/datasources/data_transfer.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_archive.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  var counter = 0;
  Future<T> value<T>(Future<Result<T>> operation) async {
    final result = await operation;
    expect(result.isSuccess, isTrue);
    return result.valueOrNull as T;
  }

  ChatHistoryRepository repository() => ChatHistoryRepository(
    openDatabase: () => databaseFactoryMemory.openDatabase('chat-${counter++}'),
  );

  List<ChatMessage> transcript(String question) => [
    ChatMessage(role: ChatMessageRole.user, text: question),
    const ChatMessage(role: ChatMessageRole.assistant, text: 'Hello!'),
  ];

  test(
    'creates, persists messages and lists most recent chats first',
    () async {
      final history = repository();
      final first = await value(history.create());
      await history.saveMessages(first.id, transcript('First question'));
      final second = await value(history.create());
      await history.saveMessages(second.id, transcript('Second  \n question'));
      expect((await value(history.list())).map((chat) => chat.title), [
        'Second question',
        'First question',
      ]);
      expect((await value(history.loadMessages(first.id))).map((m) => m.text), [
        'First question',
        'Hello!',
      ]);
      await history.delete(first.id);
      expect(await value(history.get(first.id)), isNull);
      expect(await value(history.loadMessages(first.id)), isEmpty);
    },
  );

  test('failed replies and retries round-trip', () async {
    final history = repository();
    final chat = await value(history.create());
    const failed = ChatMessage(
      role: ChatMessageRole.assistant,
      text: '',
      failed: true,
      errorKind: LlmErrorKind.rateLimited,
    );
    await history.saveMessages(chat.id, [
      const ChatMessage(role: ChatMessageRole.user, text: 'Hi'),
      failed,
    ]);
    final saved = await value(history.loadMessages(chat.id));
    expect(saved.last.failed, isTrue);
    expect(saved.last.errorKind, LlmErrorKind.rateLimited);
    await history.saveMessages(chat.id, transcript('Hi'));
    expect((await value(history.loadMessages(chat.id))).last.text, 'Hello!');
  });

  test(
    'late interrupted replies never overwrite newer conversation data',
    () async {
      final history = repository();
      final chat = await value(history.create());
      final pending = [
        const ChatMessage(role: ChatMessageRole.user, text: 'Question'),
        const ChatMessage(
          role: ChatMessageRole.assistant,
          text: '',
          failed: true,
          errorKind: LlmErrorKind.interrupted,
        ),
      ];
      final partial = [
        pending.first,
        const ChatMessage(
          role: ChatMessageRole.assistant,
          text: 'Partial',
          failed: true,
          errorKind: LlmErrorKind.interrupted,
        ),
      ];
      await history.saveMessages(chat.id, pending);
      expect(
        await value(history.saveInterruptedIfPending(chat.id, partial)),
        isTrue,
      );
      expect((await value(history.loadMessages(chat.id))).last.text, 'Partial');
      expect(
        await value(history.saveInterruptedIfPending(chat.id, partial)),
        isFalse,
      );

      await history.saveMessages(chat.id, pending);
      await history.saveMessages(chat.id, [
        ...pending,
        ...transcript('New question'),
      ]);
      expect(
        await value(history.saveInterruptedIfPending(chat.id, partial)),
        isFalse,
      );
      expect(await value(history.loadMessages(chat.id)), hasLength(4));
    },
  );

  test(
    'export, merge idempotently, resolve collisions, replace, preserve empty',
    () async {
      final source = repository();
      final first = await value(source.create());
      await source.saveMessages(first.id, transcript('Original'));
      final archive = await value(source.export());
      final target = repository();
      await target.import(archive, merge: true);
      await target.import(archive, merge: true);
      expect(await value(target.list()), hasLength(1));
      final conflict = ChatArchiveSnapshot(
        chat: ChatSummary(
          id: first.id,
          title: 'Different',
          updatedAt: DateTime.now(),
        ),
        messages: transcript('Different'),
      );
      await target.import([conflict], merge: true);
      await target.import([conflict], merge: true);
      expect(await value(target.list()), hasLength(2));
      await target.import([], merge: false);
      expect(await value(target.list()), isEmpty);
    },
  );

  test('rejects invalid archive messages before changing local data', () async {
    final history = repository();
    final chat = await value(history.create());
    expect(
      () => BackupChatArchive.parse({
        'id': chat.id,
        'title': chat.title,
        'updatedAt': chat.updatedAt.toUtc().toIso8601String(),
        'messages': [
          {'role': 'system', 'text': 'unexpected'},
        ],
      }),
      throwsFormatException,
    );
    expect(await value(history.get(chat.id)), isNotNull);
  });

  test(
    'empty chats are hidden and not exported; deleted chats reject writes',
    () async {
      final history = repository();
      final empty = await value(history.create());
      expect(await value(history.list()), isEmpty);
      expect(await value(history.export()), isEmpty);
      await history.delete(empty.id);
      expect(
        (await history.saveMessages(empty.id, transcript('Lost'))).isFailure,
        isTrue,
      );
      expect(await value(history.get(empty.id)), isNull);
    },
  );
}
