import 'dart:async';

import '../../../chat_history/data/mappers/chat_message_mapper.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/entities/topic_draft.dart';
import '../../domain/repositories/chat_session.dart';
import '../datasources/llm_chat_provider.dart';

/// Bridges the existing streaming provider while the chat screen is migrated.
class LegacyChatSessionAdapter implements ChatSessionPort {
  LegacyChatSessionAdapter(this._session) {
    final session = _session;
    if (session is OpenAiCompatibleProvider) {
      _providerUpdates = session.updates.listen((_) => _updated());
    } else {
      session.addListener(_updated);
    }
  }

  final ChatSession _session;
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
  TopicDraft? get proposedDraft =>
      _session is OpenAiCompatibleProvider ? _session.proposedDraft : null;

  @override
  AnswerUpdate? get proposedAnswerUpdate => _session is OpenAiCompatibleProvider
      ? _session.proposedAnswerUpdate
      : null;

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
        Error.throwWithStackTrace(error, stack);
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
    final subscription = _providerUpdates;
    if (subscription == null) {
      _session.removeListener(_updated);
    } else {
      unawaited(subscription.cancel());
    }
    _session.dispose();
    _disposed = true;
    unawaited(_events.close());
  }
}
