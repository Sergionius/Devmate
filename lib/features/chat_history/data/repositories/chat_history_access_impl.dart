import 'package:injectable/injectable.dart';

import '../../../chat/domain/entities/chat_message.dart';
import '../../domain/entities/chat_archive.dart';
import '../../domain/entities/chat_summary.dart';
import '../../domain/repositories/chat_history_access.dart';
import '../mappers/chat_message_mapper.dart';
import 'chat_history_repository.dart';

/// Adapts the existing transactional chat store without changing its schema.
@LazySingleton(as: ChatHistoryAccess)
class ChatHistoryAccessImpl implements ChatHistoryAccess {
  ChatHistoryAccessImpl(this._repository);

  final ChatHistoryRepository _repository;

  ChatSummary _summary(SavedChat chat) =>
      ChatSummary(id: chat.id, title: chat.title, updatedAt: chat.updatedAt);

  @override
  Future<List<ChatSummary>> list() async =>
      (await _repository.list()).map(_summary).toList(growable: false);

  @override
  Future<ChatSummary> create() async => _summary(await _repository.create());

  @override
  Future<ChatSummary?> get(String id) async {
    final chat = await _repository.get(id);
    return chat == null ? null : _summary(chat);
  }

  @override
  Future<List<ChatMessage>> loadMessages(String id) async =>
      (await _repository.loadMessages(id)).map(toChatMessage).toList();

  @override
  Future<void> saveMessages(String id, List<ChatMessage> messages) =>
      _repository.saveMessages(id, messages.map(toLegacyMessage).toList());

  @override
  Future<bool> saveInterruptedIfPending(
    String id,
    List<ChatMessage> messages,
  ) => _repository.saveInterruptedIfPending(
    id,
    messages.map(toLegacyMessage).toList(),
  );

  @override
  Future<List<ChatArchiveSnapshot>> export() async => [
    for (final archive in await _repository.export())
      ChatArchiveSnapshot(
        chat: _summary(archive.chat),
        messages: archive.messages.map(toChatMessage),
      ),
  ];

  @override
  Future<void> import(List<ChatArchiveSnapshot> chats, {required bool merge}) =>
      _repository.import([
        for (final archive in chats)
          ChatArchive(
            SavedChat(
              id: archive.chat.id,
              title: archive.chat.title,
              updatedAt: archive.chat.updatedAt,
            ),
            archive.messages.map(toLegacyMessage).toList(),
          ),
      ], merge: merge);

  @override
  Future<void> delete(String id) => _repository.delete(id);

  @override
  Future<bool> hasMessages(String id) async =>
      (await _repository.loadMessages(id)).isNotEmpty;
}
