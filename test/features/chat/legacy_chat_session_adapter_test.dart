import 'dart:async';

import 'package:devmate/data/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/repositories/legacy_chat_session_adapter.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

class _Session extends ChangeNotifier implements ChatSession {
  final _messages = <LlmChatMessage>[];
  bool disposed = false;

  @override
  List<LlmChatMessage> get history => List.unmodifiable(_messages);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    final message = LlmChatMessage(LlmRole.assistant, '');
    _messages.add(message);
    notifyListeners();
    message.text = 'hello';
    notifyListeners();
    yield 'hello';
  }

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }
}

class _ControlledSession extends ChangeNotifier implements ChatSession {
  final controller = StreamController<String>();
  final messages = <LlmChatMessage>[];
  bool disposed = false;

  @override
  List<LlmChatMessage> get history => List.unmodifiable(messages);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) {
    messages.add(LlmChatMessage(LlmRole.assistant, ''));
    notifyListeners();
    return controller.stream;
  }

  @override
  void dispose() {
    disposed = true;
    unawaited(controller.close());
    super.dispose();
  }
}

void main() {
  test('emits immutable message snapshots and lifecycle events', () async {
    final underlying = _Session();
    final adapter = LegacyChatSessionAdapter(underlying);
    final events = <ChatSessionEvent>[];
    final subscription = adapter.events.listen(events.add);
    expect(await adapter.send('question').join(), 'hello');
    expect(events.first, isA<ChatSessionStarted>());
    final updates = events.whereType<ChatSessionUpdated>().toList();
    expect(updates.first.messages.single.text, isEmpty);
    expect(updates.last.messages.single.text, 'hello');
    expect(events.last, isA<ChatSessionCompleted>());
    expect(updates.first.messages.single.text, isEmpty);
    adapter.dispose();
    expect(underlying.disposed, isTrue);
    await subscription.cancel();
  });

  test('consumer cancellation reports interruption', () async {
    final session = _ControlledSession();
    final adapter = LegacyChatSessionAdapter(session);
    final events = <ChatSessionEvent>[];
    final eventSubscription = adapter.events.listen(events.add);
    final subscription = adapter.send('question').listen((_) {});
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();
    expect(events.whereType<ChatSessionInterrupted>(), hasLength(1));
    adapter.dispose();
    await eventSubscription.cancel();
  });

  test('rejects concurrent sends and rejects sends after disposal', () async {
    final session = _ControlledSession();
    final adapter = LegacyChatSessionAdapter(session);
    final first = adapter.send('first').listen((_) {});
    await Future<void>.delayed(Duration.zero);
    await expectLater(adapter.send('second').toList(), throwsStateError);
    await first.cancel();
    adapter.dispose();
    await expectLater(adapter.send('third').toList(), throwsStateError);
  });

  test('emits failure when provider stream throws', () async {
    final session = _ControlledSession();
    final adapter = LegacyChatSessionAdapter(session);
    final events = <ChatSessionEvent>[];
    final eventSubscription = adapter.events.listen(events.add);
    final result = adapter.send('question').toList();
    await Future<void>.delayed(Duration.zero);
    session.controller.addError(StateError('failure'));
    await expectLater(result, throwsStateError);
    expect(events.whereType<ChatSessionFailed>(), hasLength(1));
    expect(events.whereType<ChatSessionInterrupted>(), isEmpty);
    adapter.dispose();
    await eventSubscription.cancel();
  });
}
