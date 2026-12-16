import 'dart:async';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_error_kind.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/chat/data/repositories/chat_reply_parser_impl.dart';
import 'package:devmate/features/chat/domain/entities/chat_context.dart';
import 'package:devmate/features/chat/domain/entities/topic_draft.dart';
import 'package:devmate/features/chat/domain/repositories/chat_reply_parser.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session.dart';
import 'package:devmate/features/chat/domain/repositories/chat_session_factory.dart';
import 'package:devmate/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:devmate/features/chat/presentation/cubit/chat_state.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_summary.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_progress_repository.dart';
import '../../support/memory_secure_storage.dart';

class _Parser implements ChatReplyParser {
  @override
  AnswerUpdate? parseAnswer(String text) => null;
  @override
  TopicDraft? parseTopic(String text) => null;
}

class _Session implements ChatSessionPort {
  final _events = StreamController<ChatSessionEvent>.broadcast(sync: true);
  final _response = StreamController<String>();
  final List<ChatMessage> _messages = [];
  bool disposed = false;
  bool? retryRequested;

  @override
  Stream<ChatSessionEvent> get events => _events.stream;
  @override
  List<ChatMessage> get messages => List.unmodifiable(_messages);
  @override
  TopicDraft? get proposedDraft => null;
  @override
  AnswerUpdate? get proposedAnswerUpdate => null;

  @override
  Stream<String> send(String prompt, {bool retry = false}) {
    retryRequested = retry;
    if (retry) {
      _messages.removeLast();
    } else {
      _messages.add(ChatMessage(role: ChatMessageRole.user, text: prompt));
    }
    _messages.add(const ChatMessage(role: ChatMessageRole.assistant, text: ''));
    _events.add(ChatSessionUpdated(_messages));
    return _response.stream;
  }

  void update(String text) {
    _messages[_messages.length - 1] = ChatMessage(
      role: ChatMessageRole.assistant,
      text: text,
    );
    _events.add(ChatSessionUpdated(_messages));
    _events.add(const ChatSessionCompleted());
    _response.add(text);
  }

  /// Simulates the adapted session contract: the last reply is marked
  /// failed and the send stream completes with the given error.
  void failWith(Object error) {
    _messages[_messages.length - 1] = const ChatMessage(
      role: ChatMessageRole.assistant,
      text: '',
      failed: true,
      errorKind: LlmErrorKind.keyRejected,
    );
    _events.add(ChatSessionUpdated(_messages));
    _response.addError(error);
  }

  @override
  void dispose() {
    disposed = true;
    unawaited(_response.close());
    unawaited(_events.close());
  }
}

class _Factory implements ChatSessionFactory {
  _Factory(this.session);
  final _Session session;
  @override
  ChatSessionPort create(ChatSessionRequest request) => session;
}

class _History implements ChatHistoryAccess {
  final saves = <List<ChatMessage>>[];
  List<ChatMessage>? interrupted;
  bool failSave = false;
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
    interrupted = List.of(messages);
    return const Result.success(true);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<ChatCubit> _makeCubit(
  _Session session, {
  _History? history,
  CatalogRepositoryImpl? catalog,
  ChatContext? context,
  ChatReplyParser? parser,
}) async {
  final settings = LlmSettingsRepository(storage: MemorySecureStorage());
  await settings.save(
    const LlmSettings(
      baseUrl: 'https://example.test',
      model: 'model',
      apiKey: 'key',
    ),
  );
  final sessionFactory = _Factory(session);
  final chatContext =
      context ??
      (history == null
          ? const NewTopicCreationContext()
          : const FreeConversationContext(chatId: 'chat'));
  final effectiveCatalog = catalog ?? CatalogRepositoryImpl(baseTopics: []);
  final progress = FakeProgressRepository();
  final cubit = ChatCubit(
    ChatCubitParameters(context: chatContext, systemPrompt: ''),
    settingsRepository: settings,
    sessionFactory: sessionFactory,
    catalog: effectiveCatalog,
    catalogEditor: effectiveCatalog,
    progress: progress,
    answerRecorder: progress,
    historyRepository: history ?? _History(),
    replyParser: parser ?? _Parser(),
  );
  await cubit.loadSettings();
  return cubit;
}

void main() {
  test(
    'streams immutable snapshots and persists pending and final turns',
    () async {
      final session = _Session();
      final history = _History();
      final cubit = await _makeCubit(session, history: history);
      expect(cubit.state.phase, ChatPhase.ready);
      final sending = cubit.send('question');
      await Future<void>.delayed(Duration.zero);
      expect(history.saves.single.last.errorKind, LlmErrorKind.interrupted);
      session.update('response');
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.messages.last.text, 'response');
      await session._response.close();
      await sending;
      expect(history.saves.last.last.text, 'response');
      expect(cubit.state.streaming, isFalse);
      await cubit.close();
    },
  );

  test(
    'retry replaces a failed reply without saving a duplicate pending turn',
    () async {
      final session = _Session()
        .._messages.addAll(const [
          ChatMessage(role: ChatMessageRole.user, text: 'question'),
          ChatMessage(
            role: ChatMessageRole.assistant,
            text: '',
            failed: true,
            errorKind: LlmErrorKind.connection,
          ),
        ]);
      final history = _History();
      final cubit = await _makeCubit(session, history: history);
      expect(cubit.retryPrompt, 'question');
      final retry = cubit.retry();
      await Future<void>.delayed(Duration.zero);
      expect(session.retryRequested, isTrue);
      expect(history.saves, isEmpty);
      session.update('fixed');
      await session._response.close();
      await retry;
      expect(history.saves.single.last.text, 'fixed');
      expect(cubit.state.messages, hasLength(2));
      await cubit.close();
    },
  );

  test('failed final history save reports a persistence error', () async {
    final session = _Session();
    final history = _History();
    final cubit = await _makeCubit(session, history: history);
    final sending = cubit.send('question');
    await Future<void>.delayed(Duration.zero);
    history.failSave = true;
    session.update('response');
    await session._response.close();
    await sending;
    expect(cubit.state.persistenceError, isTrue);
    expect(cubit.state.streaming, isFalse);
    await cubit.close();
  });

  test('failed pending history save prevents sending', () async {
    final session = _Session();
    final cubit = await _makeCubit(
      session,
      history: _History()..failSave = true,
    );
    await cubit.send('question');
    expect(cubit.state.persistenceError, isTrue);
    expect(cubit.state.streaming, isFalse);
    expect(session.messages, isEmpty);
    await cubit.close();
  });

  test('unconfigured settings never create a session', () async {
    final session = _Session();
    final settings = LlmSettingsRepository(storage: MemorySecureStorage());
    final factory = _Factory(session);
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final progress = FakeProgressRepository();
    final cubit = ChatCubit(
      const ChatCubitParameters(
        context: FreeConversationContext(),
        systemPrompt: '',
      ),
      settingsRepository: settings,
      sessionFactory: factory,
      catalog: catalog,
      catalogEditor: catalog,
      progress: progress,
      answerRecorder: progress,
      historyRepository: _History(),
      replyParser: _Parser(),
    );
    await cubit.loadSettings();
    expect(cubit.state.phase, ChatPhase.ready);
    expect(cubit.state.configured, isFalse);
    expect(cubit.sessionReady, isFalse);
    await cubit.send('question');
    expect(session.messages, isEmpty);
    await cubit.close();
  });

  test('topic proposal is saved only after confirmation', () async {
    final catalog = CatalogRepositoryImpl(baseTopics: []);
    final session = _Session();
    final cubit = await _makeCubit(
      session,
      catalog: catalog,
      parser: const ChatReplyParserImpl(),
    );
    final sending = cubit.send('create topic');
    await Future<void>.delayed(Duration.zero);
    session.update(
      '{"title":"Dart","questions":[{"prompt":"Q?","answer":"A"}]}',
    );
    await session._response.close();
    await sending;
    expect(catalog.topics, isEmpty);
    expect(cubit.state.draft?.title, 'Dart');
    expect(await cubit.applyDraft(), ChatSaveOutcome.contentAdded);
    expect(catalog.topics.single.title, 'Dart');
    expect(cubit.state.draft, isNull);
    await cubit.close();
  });

  test('answer edit is applied only after confirmation', () async {
    final catalog = CatalogRepositoryImpl(
      baseTopics: [
        InterviewTopic('t1', 'Topic', '', [
          const InterviewQuestion('q1', 'Old?', 'Old'),
        ]),
      ],
    );
    final session = _Session();
    final cubit = await _makeCubit(
      session,
      catalog: catalog,
      context: const QuestionEditingContext(questionId: 'q1'),
      parser: const ChatReplyParserImpl(),
    );
    final sending = cubit.send('update');
    await Future<void>.delayed(Duration.zero);
    session.update('{"action":"update_answer","prompt":"New?","answer":"New"}');
    await session._response.close();
    await sending;
    expect(catalog.topicById('t1')!.questions.single.answer, 'Old');
    expect(cubit.state.answerUpdate?.answer, 'New');
    expect(await cubit.replaceAnswer(), ChatSaveOutcome.answerReplaced);
    expect(catalog.topicById('t1')!.questions.single.answer, 'New');
    await cubit.close();
  });

  test(
    'provider failures never surface as history persistence errors',
    () async {
      final session = _Session();
      final history = _History();
      final cubit = await _makeCubit(session, history: history);
      final sending = cubit.send('question');
      await Future<void>.delayed(Duration.zero);
      session.failWith(const ChatStreamFailure());
      await sending;
      expect(cubit.state.persistenceError, isFalse);
      expect(cubit.state.streaming, isFalse);
      expect(cubit.state.messages.last.failed, isTrue);
      expect(history.saves.last.last.failed, isTrue);
      await cubit.close();
    },
  );

  test('unexpected session errors clear streaming and propagate', () async {
    final session = _Session();
    final cubit = await _makeCubit(session);
    final sending = cubit.send('question');
    await Future<void>.delayed(Duration.zero);
    session.failWith(StateError('broken session'));
    await expectLater(sending, throwsStateError);
    expect(cubit.state.streaming, isFalse);
    expect(cubit.state.persistenceError, isFalse);
    await cubit.close();
  });

  test('closing during a reply persists an interrupted snapshot', () async {
    final session = _Session();
    final history = _History();
    final cubit = await _makeCubit(session, history: history);
    final sending = cubit.send('question');
    await Future<void>.delayed(Duration.zero);
    session.update('partial');
    await Future<void>.delayed(Duration.zero);
    await cubit.close();
    await sending;
    expect(session.disposed, isTrue);
    expect(history.interrupted?.last.failed, isTrue);
    expect(history.interrupted?.last.errorKind, LlmErrorKind.interrupted);
  });
}
