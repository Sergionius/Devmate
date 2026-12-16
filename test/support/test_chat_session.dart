import 'dart:async';

import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/mappers/chat_message_mapper.dart';
import 'package:devmate/features/chat/data/repositories/provider_chat_session.dart';
import 'package:devmate/features/chat/domain/entities/topic_draft.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session_factory.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:flutter/foundation.dart';

/// Test-only compatibility for notifier-backed fakes used by older tests.
abstract interface class TestLegacySession implements Listenable {
  List<LlmChatMessage> get history;
  Stream<String> sendMessageStream(String prompt, {bool retry = false});
  void dispose();
}

class TestSessionFactory implements ChatSessionFactory {
  const TestSessionFactory(this.factory);
  final Object Function(LlmSettings, String) factory;

  @override
  ChatSessionPort create(ChatSessionRequest request) {
    final session = factory(request.settings, request.systemPrompt);
    if (session is OpenAiCompatibleProvider) {
      return ProviderChatSession(session);
    }
    return TestSessionAdapter(session as TestLegacySession);
  }
}

class TestSessionAdapter implements ChatSessionPort {
  TestSessionAdapter(this._session) {
    _session.addListener(_updated);
  }

  final TestLegacySession _session;
  final _events = StreamController<ChatSessionEvent>.broadcast(sync: true);
  bool _disposed = false;
  bool _streaming = false;

  @override
  List<ChatMessage> get messages =>
      List.unmodifiable(_session.history.map(toChatMessage));
  @override
  Stream<ChatSessionEvent> get events => _events.stream;
  @override
  TopicDraft? get proposedDraft => null;
  @override
  AnswerUpdate? get proposedAnswerUpdate => null;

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
        // Same boundary adaptation as ProviderChatSession: raw provider
        // errors become the typed Domain failure with the original stack.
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
    _session.removeListener(_updated);
    _session.dispose();
    _disposed = true;
    unawaited(_events.close());
  }
}
