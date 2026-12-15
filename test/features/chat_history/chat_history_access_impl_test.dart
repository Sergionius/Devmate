import 'package:devmate/features/ai_settings/domain/entities/llm_error_kind.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

import '../../support/result_helpers.dart';

void main() {
  test('repository persists immutable Domain message snapshots', () async {
    final history = ChatHistoryRepository(
      openDatabase: () => databaseFactoryMemory.openDatabase('snapshot-test'),
    );
    final chat = await requireSuccess(history.create());
    const message = ChatMessage(
      role: ChatMessageRole.assistant,
      text: 'interrupted',
      failed: true,
      errorKind: LlmErrorKind.interrupted,
      errorDetail: 'detail',
    );
    await history.saveMessages(chat.id, [
      const ChatMessage(role: ChatMessageRole.user, text: 'question'),
      message,
    ]);
    final messages = await requireSuccess(history.loadMessages(chat.id));
    expect(messages.last.role, ChatMessageRole.assistant);
    expect(messages.last.errorKind, LlmErrorKind.interrupted);
    expect(messages.last.errorDetail, 'detail');
    expect(
      (await requireSuccess(history.export())).single.messages.last.text,
      'interrupted',
    );
    expect(() => messages.add(message), throwsUnsupportedError);
  });
}
