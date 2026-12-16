import 'dart:async';

import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/repositories/provider_chat_session.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session.dart';
import 'package:flutter_test/flutter_test.dart';

class _Session extends OpenAiCompatibleProvider {
  _Session()
    : super(
        settings: const LlmSettings(baseUrl: "", model: "", apiKey: ""),
        systemPrompt: '',
      );
  final _updates = StreamController<void>.broadcast(sync: true);
  @override
  Stream<void> get updates => _updates.stream;
  final _messages = <LlmChatMessage>[];
  bool disposed = false;

  @override
  List<LlmChatMessage> get history => List.unmodifiable(_messages);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    final message = LlmChatMessage(LlmRole.assistant, '');
    _messages.add(message);
    _updates.add(null);
    message.text = 'hello';
    _updates.add(null);
    yield 'hello';
  }

  @override
  void dispose() {
    disposed = true;
    unawaited(_updates.close());
    super.dispose();
  }
}

class _ControlledSession extends OpenAiCompatibleProvider {
  _ControlledSession()
    : super(
        settings: const LlmSettings(baseUrl: "", model: "", apiKey: ""),
        systemPrompt: '',
      );
  final _updates = StreamController<void>.broadcast(sync: true);
  @override
  Stream<void> get updates => _updates.stream;
  final controller = StreamController<String>();
  final messages = <LlmChatMessage>[];
  bool disposed = false;

  @override
  List<LlmChatMessage> get history => List.unmodifiable(messages);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) {
    messages.add(LlmChatMessage(LlmRole.assistant, ''));
    _updates.add(null);
    return controller.stream;
  }

  @override
  void dispose() {
    disposed = true;
    unawaited(controller.close());
    unawaited(_updates.close());
    super.dispose();
  }
}

void main() {
  test('emits immutable message snapshots and lifecycle events', () async {
    final underlying = _Session();
    final adapter = ProviderChatSession(underlying);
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
    final adapter = ProviderChatSession(session);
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
    final adapter = ProviderChatSession(session);
    final first = adapter.send('first').listen((_) {});
    await Future<void>.delayed(Duration.zero);
    await expectLater(adapter.send('second').toList(), throwsStateError);
    await first.cancel();
    adapter.dispose();
    await expectLater(adapter.send('third').toList(), throwsStateError);
  });

  test('emits failure when provider stream throws', () async {
    final session = _ControlledSession();
    final adapter = ProviderChatSession(session);
    final events = <ChatSessionEvent>[];
    final eventSubscription = adapter.events.listen(events.add);
    final result = adapter.send('question').toList();
    await Future<void>.delayed(Duration.zero);
    session.controller.addError(StateError('failure'));
    // The raw provider error is adapted to the typed Domain failure.
    await expectLater(result, throwsA(isA<ChatStreamFailure>()));
    expect(events.whereType<ChatSessionFailed>(), hasLength(1));
    expect(events.whereType<ChatSessionInterrupted>(), isEmpty);
    adapter.dispose();
    await eventSubscription.cancel();
  });
}
