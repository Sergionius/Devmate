import '../../../../core/result/result.dart';
import '../entities/chat_archive.dart';
import '../entities/chat_message.dart';
import '../entities/chat_summary.dart';

/// Operations needed by the conversation history screen.
abstract interface class ChatHistoryAccess {
  Future<Result<List<ChatSummary>>> list();
  Future<Result<ChatSummary>> create();
  Future<Result<ChatSummary?>> get(String id);
  Future<Result<List<ChatMessage>>> loadMessages(String id);
  Future<Result<void>> saveMessages(String id, List<ChatMessage> messages);
  Future<Result<bool>> saveInterruptedIfPending(
    String id,
    List<ChatMessage> messages,
  );
  Future<Result<List<ChatArchiveSnapshot>>> export();
  Future<Result<void>> import(
    List<ChatArchiveSnapshot> chats, {
    required bool merge,
  });
  Future<Result<void>> delete(String id);
  Future<Result<bool>> hasMessages(String id);
}
