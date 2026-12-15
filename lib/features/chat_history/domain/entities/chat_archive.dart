import '../../../chat/domain/entities/chat_message.dart';
import 'chat_summary.dart';

/// Snapshot of one conversation for export and restore.
class ChatArchiveSnapshot {
  ChatArchiveSnapshot({
    required this.chat,
    required Iterable<ChatMessage> messages,
  }) : messages = List.unmodifiable(messages);

  final ChatSummary chat;
  final List<ChatMessage> messages;
}
