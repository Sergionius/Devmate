import '../../../../core/errors/app_failure.dart';
import '../../../chat_history/domain/entities/chat_message.dart';
import '../entities/topic_draft.dart';

/// An expected provider failure while streaming a chat response.
///
/// The session contract distinguishes four outcomes of a send request:
///
/// - Expected provider failures arrive as this typed failure thrown by
///   [ChatSessionPort.send] after the session has emitted a
///   [ChatSessionFailed] event and published the failed immutable message
///   snapshot (`ChatMessage.failed` with the classified error kind). It
///   carries no raw provider diagnostics; user-facing detail is rendered
///   from the message snapshot only.
/// - Interrupted generation is not a failure: cancelling the send stream or
///   disposing the session emits [ChatSessionInterrupted] and leaves the
///   recovery policy to the owner.
/// - History persistence trouble is reported through typed operation
///   results ([Result]) by the calling use cases, never through throws.
/// - Every other thrown object is an unexpected session programming error
///   (misuse of the contract or a broken session). Callers must propagate
///   it with its original stack trace instead of classifying it as an
///   expected failure.
final class ChatStreamFailure extends NetworkFailure {
  const ChatStreamFailure() : super.requestFailed();
}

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

  /// Streams the reply incrementally. Expected provider failures complete
  /// the stream with [ChatStreamFailure] after emitting [ChatSessionFailed]
  /// and publishing the failed message snapshot; misuse of the contract
  /// (a disposed session, an overlapping send, an invalid retry) throws a
  /// programming error, currently [StateError], which callers must not
  /// swallow.
  Stream<String> send(String prompt, {bool retry = false});

  /// Cancels the active request. The owner must persist an interrupted turn
  /// before or after disposal; events are not guaranteed once disposed.
  void dispose();
}
