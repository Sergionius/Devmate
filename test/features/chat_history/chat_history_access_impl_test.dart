import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/domain/entities/chat_message.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_access_impl.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  test('reads and writes legacy history through immutable snapshots', () async {
    final legacy = ChatHistoryRepository(
      openDatabase: () => databaseFactoryMemory.openDatabase('snapshot-test'),
    );
    final adapter = ChatHistoryAccessImpl(legacy);
    final original = await legacy.create();
    final legacyMessage =
        LlmChatMessage(LlmRole.assistant, 'interrupted', failed: true)
          ..errorKind = LlmErrorKind.interrupted
          ..errorDetail = 'detail';
    await legacy.saveMessages(original.id, [
      LlmChatMessage(LlmRole.user, 'question'),
      legacyMessage,
    ]);
    final messages = await adapter.loadMessages(original.id);
    expect(messages.last.role, ChatMessageRole.assistant);
    expect(messages.last.errorKind, LlmErrorKind.interrupted);
    expect(messages.last.errorDetail, 'detail');
    legacyMessage.text = 'mutated';
    expect(messages.last.text, 'interrupted');
    await adapter.saveMessages(original.id, messages);
    expect((await legacy.loadMessages(original.id)).last.text, 'interrupted');
    final archive = (await adapter.export()).single;
    expect(archive.chat.id, original.id);
    expect(archive.messages.last.text, 'interrupted');
    expect(archive.messages.clear, throwsUnsupportedError);
  });
}
