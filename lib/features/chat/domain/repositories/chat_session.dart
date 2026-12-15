import '../../../chat_history/domain/entities/chat_message.dart';
import '../entities/topic_draft.dart';

/// Session events are immutable snapshots; provider-specific types stay in Data.
sealed class ChatSessionEvent {
  const ChatSessionEvent();
}

class ChatSessionStarted extends ChatSessionEvent {
  const ChatSessionStarted();
}

class ChatSessionCompleted extends ChatSessionEvent {
  const ChatSessionCompleted();
}

class ChatSessionFailed extends ChatSessionEvent {
  const ChatSessionFailed();
}

class ChatSessionInterrupted extends ChatSessionEvent {
  const ChatSessionInterrupted();
}

class ChatSessionUpdated extends ChatSessionEvent {
  ChatSessionUpdated(Iterable<ChatMessage> messages)
    : messages = List.unmodifiable(messages);
  final List<ChatMessage> messages;
}

/// A cancellable streaming session, owned by a single chat screen.
abstract interface class ChatSessionPort {
  List<ChatMessage> get messages;

  /// Broadcast events are not replayed; subscribe before starting a request.
  Stream<ChatSessionEvent> get events;
  TopicDraft? get proposedDraft;
  AnswerUpdate? get proposedAnswerUpdate;
  Stream<String> send(String prompt, {bool retry = false});

  /// Cancels the active request. The owner must persist an interrupted turn
  /// before or after disposal; events are not guaranteed once disposed.
  void dispose();
}
