import 'dart:async';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_error_kind.dart';
import 'package:devmate/features/chat/domain/entities/chat_context.dart';
import 'package:devmate/features/chat/domain/entities/topic_draft.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session.dart';
import 'package:devmate/features/chat/domain/usecases/send_chat_message.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSession implements ChatSessionPort {
  _FakeSession([List<ChatMessage>? messages]) : _messages = messages ?? [];

  final List<ChatMessage> _messages;
  final _events = StreamController<ChatSessionEvent>.broadcast(sync: true);

  /// Configured outcome of the next send, mirroring the session contract:
  /// an expected provider failure is thrown after the last message is
  /// marked failed; anything else is a programming error.
  Object? thrownAfterStart;
  StackTrace? thrownStack;
  LlmErrorKind? replyErrorKind;
  String streamedText = '';
  var sendCount = 0;

  @override
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  @override
  Stream<ChatSessionEvent> get events => _events.stream;
  @override
  TopicDraft? get proposedDraft => null;
  @override
  AnswerUpdate? get proposedAnswerUpdate => null;

  @override
  Stream<String> send(String prompt, {bool retry = false}) async* {
    sendCount++;
    if (retry) {
      _messages.removeLast();
    } else {
      _messages.add(ChatMessage(role: ChatMessageRole.user, text: prompt));
    }
    _messages.add(
      ChatMessage(
        role: ChatMessageRole.assistant,
        text: streamedText,
        failed: replyErrorKind != null,
        errorKind: replyErrorKind,
      ),
    );
    if (thrownAfterStart case final thrown?) {
      final stack = thrownStack;
      if (stack != null) {
        Error.throwWithStackTrace(thrown, stack);
      }
      throw thrown;
    }
  }

  @override
  void dispose() {
    unawaited(_events.close());
  }
}

class _RecordingHistory implements ChatHistoryAccess {
  final saves = <List<ChatMessage>>[];
  List<ChatMessage>? interrupted;
  bool failSave = false;
  var interruptedSaveCalls = 0;

  @override
  Future<Result<ChatSummary?>> get(String id) async => Result.success(
    ChatSummary(id: id, title: '', updatedAt: DateTime.utc(2025)),
  );

  @override
  Future<Result<List<ChatMessage>>> loadMessages(String id) async =>
      const Result.success([]);

  @override
  Future<Result<void>> saveMessages(
    String id,
    List<ChatMessage> messages,
  ) async {
    if (failSave) return const Result.failure(StorageFailure.write());
    saves.add(List.of(messages));
    return Result.voidSuccess();
  }

  @override
  Future<Result<bool>> saveInterruptedIfPending(
    String id,
    List<ChatMessage> messages,
  ) async {
    if (failSave) return const Result.failure(StorageFailure.write());
    interruptedSaveCalls++;
    interrupted = List.of(messages);
    return const Result.success(true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A stack trace sentinel proving the original stack travels with the error.
class _MarkerStack implements StackTrace {
  @override
  String toString() => 'marker-stack';
}

void main() {
  test('provider failure with history persists the failed turn and reports the typed failure', () async {
    final session = _FakeSession()
      ..replyErrorKind = LlmErrorKind.keyRejected
      ..thrownAfterStart = const ChatStreamFailure();
    final history = _RecordingHistory();
    final useCase = SendChatMessage(historyRepository: history);

    final result = await useCase(
      context: const FreeConversationContext(chatId: 'chat'),
      session: session,
      prompt: 'question',
    );

    expect(result.failureOrNull, isA<ChatStreamFailure>());
    expect(result.failureOrNull, isNot(isA<StorageFailure>()));
    expect(session.sendCount, 1);
    // Pending turn saved before the send, failed turn persisted after.
    expect(history.saves, hasLength(2));
    expect(history.saves.first.last.errorKind, LlmErrorKind.interrupted);
    expect(history.saves.last.last.failed, isTrue);
    expect(history.saves.last.last.errorKind, LlmErrorKind.keyRejected);
  });

  test(
    'provider failure without history still reports the typed failure',
    () async {
      final session = _FakeSession()
        ..replyErrorKind = LlmErrorKind.connection
        ..thrownAfterStart = const ChatStreamFailure();
      const useCase = SendChatMessage();

      final result = await useCase(
        context: const NewTopicCreationContext(),
        session: session,
        prompt: 'question',
      );

      expect(result.failureOrNull, isA<ChatStreamFailure>());
      expect(session.messages.last.failed, isTrue);
    },
  );

  test('a failed reply snapshot without a thrown error is still a provider failure', () async {
    // Sessions may report some failures (like empty replies) only through
    // the marked snapshot; the send must not become a success then.
    final session = _FakeSession()..replyErrorKind = LlmErrorKind.emptyReply;
    final history = _RecordingHistory();
    final useCase = SendChatMessage(historyRepository: history);

    final result = await useCase(
      context: const FreeConversationContext(chatId: 'chat'),
      session: session,
      prompt: 'question',
    );

    expect(result.failureOrNull, isA<ChatStreamFailure>());
    // The failed turn is still persisted.
    expect(history.saves, hasLength(2));
    expect(history.saves.last.last.errorKind, LlmErrorKind.emptyReply);
  });

  test('a failed pending history write prevents the send and reports a storage failure', () async {
    final session = _FakeSession();
    final history = _RecordingHistory()..failSave = true;
    var accepted = false;
    final useCase = SendChatMessage(historyRepository: history);

    final result = await useCase(
      context: const FreeConversationContext(chatId: 'chat'),
      session: session,
      prompt: 'question',
      onAccepted: () => accepted = true,
    );

    expect(result.failureOrNull, isA<StorageFailure>());
    expect(accepted, isFalse);
    expect(session.sendCount, 0);
    expect(session.messages, isEmpty);
  });

  test(
    'a failed final history write outranks reporting the provider failure',
    () async {
      final session = _FakeSession()
        ..replyErrorKind = LlmErrorKind.keyRejected
        ..thrownAfterStart = const ChatStreamFailure();
      final history = _RecordingHistory()..failSave = true;
      final useCase = SendChatMessage(historyRepository: history);

      final result = await useCase(
        context: const FreeConversationContext(chatId: 'chat'),
        session: session,
        prompt: 'question',
      );

      expect(result.failureOrNull, isA<StorageFailure>());
      expect(result.failureOrNull, isNot(isA<ChatStreamFailure>()));
    },
  );

  test(
    'interrupted generation replaces the pending message and is not a failure',
    () async {
      final session = _FakeSession([
        const ChatMessage(role: ChatMessageRole.user, text: 'question'),
        const ChatMessage(
          role: ChatMessageRole.assistant,
          text: '',
          failed: true,
          errorKind: LlmErrorKind.connection,
        ),
      ])..streamedText = 'partial';
      final history = _RecordingHistory();
      final useCase = SendChatMessage(historyRepository: history);

      final result = await useCase(
        context: const FreeConversationContext(chatId: 'chat'),
        session: session,
        prompt: 'question',
        retry: true,
        isInterrupted: () => true,
      );

      expect(result.isSuccess, isTrue);
      expect(history.saves, isEmpty);
      expect(history.interruptedSaveCalls, 1);
      expect(history.interrupted, hasLength(2));
      expect(history.interrupted?.last.failed, isTrue);
      expect(history.interrupted?.last.errorKind, LlmErrorKind.interrupted);
      expect(history.interrupted?.last.text, 'partial');
    },
  );

  test(
    'retry skips the pending save but persists the final turn once',
    () async {
      final session = _FakeSession([
        const ChatMessage(role: ChatMessageRole.user, text: 'question'),
        const ChatMessage(
          role: ChatMessageRole.assistant,
          text: '',
          failed: true,
          errorKind: LlmErrorKind.connection,
        ),
      ]);
      final history = _RecordingHistory();
      final useCase = SendChatMessage(historyRepository: history);

      final result = await useCase(
        context: const FreeConversationContext(chatId: 'chat'),
        session: session,
        prompt: 'question',
        retry: true,
      );

      expect(result.isSuccess, isTrue);
      expect(history.saves, hasLength(1));
      expect(history.saves.single, hasLength(2));
      expect(history.saves.single.first.text, 'question');
    },
  );

  test('disposed-session misuse propagates the programming error', () async {
    final session = _FakeSession()
      ..thrownAfterStart = StateError('Session has been disposed');
    final history = _RecordingHistory();
    final useCase = SendChatMessage(historyRepository: history);

    await expectLater(
      useCase(
        context: const FreeConversationContext(chatId: 'chat'),
        session: session,
        prompt: 'question',
      ),
      throwsStateError,
    );
    // The pending snapshot survives; no final persistence happened.
    expect(history.saves, hasLength(1));
    expect(history.saves.single, hasLength(2));
  });

  test('overlapping send misuse propagates the programming error', () async {
    final session = _FakeSession()
      ..thrownAfterStart = StateError('A response is already in progress');
    const useCase = SendChatMessage();

    await expectLater(
      useCase(
        context: const NewTopicCreationContext(),
        session: session,
        prompt: 'question',
      ),
      throwsStateError,
    );
  });

  test(
    'unexpected thrown errors propagate with their original stack traces',
    () async {
      final sentinel = StateError('unexpected session bug');
      final marker = _MarkerStack();
      final session = _FakeSession()
        ..thrownAfterStart = sentinel
        ..thrownStack = marker;
      const useCase = SendChatMessage();

      Object? caught;
      StackTrace? caughtStack;
      try {
        await useCase(
          context: const NewTopicCreationContext(),
          session: session,
          prompt: 'question',
        );
      } catch (error, stackTrace) {
        caught = error;
        caughtStack = stackTrace;
      }

      expect(caught, same(sentinel));
      expect(caughtStack.toString(), 'marker-stack');
    },
  );
}
