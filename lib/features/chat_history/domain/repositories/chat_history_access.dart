import '../../../chat/domain/entities/chat_message.dart';
import '../entities/chat_archive.dart';
import '../entities/chat_summary.dart';

/// Operations needed by the conversation history screen.
abstract interface class ChatHistoryAccess {
  Future<List<ChatSummary>> list();
  Future<ChatSummary> create();
  Future<ChatSummary?> get(String id);
  Future<List<ChatMessage>> loadMessages(String id);
  Future<void> saveMessages(String id, List<ChatMessage> messages);
  Future<bool> saveInterruptedIfPending(String id, List<ChatMessage> messages);
  Future<List<ChatArchiveSnapshot>> export();
  Future<void> import(List<ChatArchiveSnapshot> chats, {required bool merge});
  Future<void> delete(String id);
  Future<bool> hasMessages(String id);
}
