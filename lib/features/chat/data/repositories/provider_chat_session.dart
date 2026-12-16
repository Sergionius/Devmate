import 'dart:async';

import '../../../chat_history/domain/entities/chat_message.dart';
import '../../domain/entities/topic_draft.dart';
import '../../domain/repositories/chat_session.dart';
import '../datasources/llm_chat_provider.dart';
import '../mappers/chat_message_mapper.dart';

/// Adapts the provider's streaming updates to immutable domain events.
class ProviderChatSession implements ChatSessionPort {
  ProviderChatSession(this._session) {
    _providerUpdates = _session.updates.listen((_) => _updated());
  }

  final OpenAiCompatibleProvider _session;
  final _events = StreamController<ChatSessionEvent>.broadcast(sync: true);
  StreamSubscription<void>? _providerUpdates;
  bool _disposed = false;
  bool _streaming = false;

  @override
  List<ChatMessage> get messages =>
      List.unmodifiable(_session.history.map(toChatMessage));

  @override
  Stream<ChatSessionEvent> get events => _events.stream;

  @override
  TopicDraft? get proposedDraft => _session.proposedDraft;

  @override
  AnswerUpdate? get proposedAnswerUpdate => _session.proposedAnswerUpdate;

  void _updated() {
    if (!_disposed) _events.add(ChatSessionUpdated(messages));
  }

  @override
  Stream<String> send(String prompt, {bool retry = false}) async* {
    if (_disposed) throw StateError('Session has been disposed');
    if (_streaming) throw StateError('A response is already in progress');
    _streaming = true;
    _events.add(const ChatSessionStarted());
    var completed = false;
    var failed = false;
    try {
      yield* _session.sendMessageStream(prompt, retry: retry).handleError((
        Object error,
        StackTrace stack,
      ) {
        failed = true;
        if (!_disposed) _events.add(const ChatSessionFailed());
        // Expected provider failure: adapt the raw provider error to the
        // typed Domain failure while preserving the original stack trace;
        // the immutable snapshot already carries the classified error kind.
        Error.throwWithStackTrace(const ChatStreamFailure(), stack);
      });
      completed = true;
      if (!_disposed) {
        final failed = messages.isNotEmpty && messages.last.failed;
        _events.add(
          failed ? const ChatSessionFailed() : const ChatSessionCompleted(),
        );
      }
    } catch (_) {
      if (!failed && !_disposed) _events.add(const ChatSessionFailed());
      failed = true;
      rethrow;
    } finally {
      _streaming = false;
      if (!_disposed && !completed && !failed) {
        _events.add(const ChatSessionInterrupted());
      }
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    unawaited(_providerUpdates?.cancel());
    _session.dispose();
    _disposed = true;
    unawaited(_events.close());
  }
}
