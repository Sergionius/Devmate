import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/ai_settings/domain/repositories/ai_settings_repository.dart';
import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/datasources/topic_draft_parser.dart';
import 'package:devmate/features/chat/data/mappers/chat_message_mapper.dart';
import 'package:devmate/features/chat/data/repositories/chat_reply_parser_impl.dart';
import 'package:devmate/features/chat/data/repositories/chat_session_factory_impl.dart';
import 'package:devmate/features/chat/domain/entities/chat_context.dart';
import 'package:devmate/features/chat/presentation/cubit/chat_cubit.dart';
import 'package:devmate/features/chat/presentation/cubit/chat_state.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_repository.dart';
import 'package:devmate/features/chat_history/domain/entities/chat_message.dart';
import 'package:devmate/features/chat_history/domain/repositories/chat_history_access.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

import '../../support/fake_progress_repository.dart';
import '../../support/memory_secure_storage.dart';
import '../../support/result_helpers.dart';
import '../../support/test_chat_session.dart';

class _UnusedChatHistory implements ChatHistoryAccess {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

LlmSettingsRepository _settingsRepo() =>
    LlmSettingsRepository(storage: MemorySecureStorage());

class _MemoryTopicsRepository implements UserTopicsDataSource {
  final savedTopics = <List<Map<String, dynamic>>>[];
  final savedExtra = <Map<String, List<Map<String, dynamic>>>>[];
  final savedOverrides = <Map<String, dynamic>>[];

  @override
  Future<List<Map<String, dynamic>>> load() async => const [];

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async => const {};

  @override
  Future<Map<String, dynamic>> loadOverrides() async => const {};

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async =>
      savedTopics.add(topics);

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async =>
      savedExtra.add(extra);

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async =>
      savedOverrides.add(overrides);
}

class _FakeSession extends ChangeNotifier implements TestLegacySession {
  _FakeSession(this._replies);

  final List<Object> _replies;
  final List<LlmChatMessage> _history = [];
  var _replyIndex = 0;
  StreamController<String>? _pending;

  @override
  List<LlmChatMessage> get history => List.unmodifiable(_history);

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) {
    if (retry) {
      _history.removeLast();
      assert(_history.last.text == prompt);
    } else {
      _history.add(LlmChatMessage(LlmRole.user, prompt));
    }
    _history.add(LlmChatMessage(LlmRole.assistant, ''));
    notifyListeners();
    final reply = _replyIndex < _replies.length ? _replies[_replyIndex++] : '';
    if (reply is Stream<String>) {
      final controller = StreamController<String>();
      _pending = controller;
      reply.listen(
        controller.add,
        onError: controller.addError,
        onDone: () {
          _pending = null;
          unawaited(controller.close());
        },
        cancelOnError: true,
      );
      return controller.stream;
    }
    return _streamReply(reply);
  }

  Stream<String> _streamReply(Object reply) async* {
    if (reply is Exception) throw reply;
    if (reply is Error) throw reply;
    for (final chunk in (reply as String).split('|')) {
      _history.last.text += chunk;
      notifyListeners();
      yield chunk;
    }
  }

  @override
  void dispose() {
    final pending = _pending;
    _pending = null;
    unawaited(pending?.close());
    super.dispose();
  }
}

class _ProposalSession extends OpenAiCompatibleProvider {
  _ProposalSession({this.topic, this.answer})
    : super(
        settings: const LlmSettings(
          baseUrl: 'https://api.test/v1',
          model: 'm',
          apiKey: 'k',
        ),
        systemPrompt: '',
      );
  final TopicDraft? topic;
  final AnswerUpdate? answer;
  final List<LlmChatMessage> _messages = [];
  @override
  TopicDraft? get proposedDraft => topic;
  @override
  AnswerUpdate? get proposedAnswerUpdate => answer;
  @override
  List<LlmChatMessage> get history => List.unmodifiable(_messages);
  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    _messages.addAll([
      LlmChatMessage(LlmRole.user, prompt),
      LlmChatMessage(LlmRole.assistant, 'Here is my proposal.'),
    ]);
    yield 'Here is my proposal.';
  }
}

ChatCubit _newCubit({
  required AiSettingsRepository settingsRepository,
  CatalogRepositoryImpl? catalog,
  ChatContext? context,
  String? appendToTopic,
  String? editQuestionId,
  ChatHistoryAccess? historyRepository,
  String? chatId,
  Object Function(LlmSettings, String)? sessionFactory,
}) {
  final factory = historyRepository == null && sessionFactory != null
      ? TestSessionFactory(sessionFactory)
      : const ChatSessionFactoryImpl();
  final chatContext =
      context ??
      switch ((appendToTopic, editQuestionId, chatId)) {
        (final topicId?, _, _) => TopicExtensionContext(topicId: topicId),
        (_, final questionId?, _) => QuestionEditingContext(
          questionId: questionId,
        ),
        (_, _, final id?) => FreeConversationContext(chatId: id),
        _ => const NewTopicCreationContext(),
      };
  final effectiveCatalog = catalog ?? CatalogRepositoryImpl(baseTopics: []);
  final progress = FakeProgressRepository();
  return ChatCubit(
    ChatCubitParameters(context: chatContext, systemPrompt: ''),
    settingsRepository: settingsRepository,
    sessionFactory: factory,
    catalog: effectiveCatalog,
    catalogEditor: effectiveCatalog,
    progress: progress,
    answerRecorder: progress,
    historyRepository: historyRepository ?? _UnusedChatHistory(),
    replyParser: const ChatReplyParserImpl(),
  );
}

ChatCubit _chatCubit({
  required LlmSettingsRepository settingsRepository,
  CatalogRepositoryImpl? catalog,
  String? appendToTopic,
  String? editQuestionId,
  required _FakeSession session,
}) {
  final viewModel = _newCubit(
    settingsRepository: settingsRepository,
    catalog: catalog,
    appendToTopic: appendToTopic,
    editQuestionId: editQuestionId,
    sessionFactory: (_, _) => session,
  );
  return viewModel;
}

Future<LlmSettingsRepository> _configuredRepo() async {
  final repo = _settingsRepo();
  await repo.save(
    const LlmSettings(baseUrl: 'https://api.test/v1', model: 'm', apiKey: 'k'),
  );
  return repo;
}

class _FailingChatHistoryRepository extends ChatHistoryRepository {
  _FailingChatHistoryRepository()
    : super(
        openDatabase: () =>
            databaseFactoryMemory.openDatabase('failing-chat-history'),
      );

  @override
  Future<Result<void>> saveMessages(
    String id,
    List<ChatMessage> messages,
  ) async => const Result.failure(StorageFailure.write());
}

class _DelayedFinalSaveRepository extends ChatHistoryRepository {
  _DelayedFinalSaveRepository(String databaseName)
    : super(
        openDatabase: () => databaseFactoryMemory.openDatabase(databaseName),
      );

  final started = Completer<void>();
  final release = Completer<void>();
  int writes = 0;

  @override
  Future<Result<void>> saveMessages(
    String id,
    List<ChatMessage> messages,
  ) async {
    writes++;
    if (writes == 2) {
      started.complete();
      await release.future;
    }
    return super.saveMessages(id, messages);
  }
}

class _DelayedInterruptedSaveRepository extends ChatHistoryRepository {
  _DelayedInterruptedSaveRepository()
    : super(
        openDatabase: () =>
            databaseFactoryMemory.openDatabase('race-final-save'),
      );

  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<Result<bool>> saveInterruptedIfPending(
    String id,
    List<ChatMessage> messages,
  ) async {
    started.complete();
    await release.future;
    return super.saveInterruptedIfPending(id, messages);
  }
}

Future<HttpServer> _pausedServer(
  Completer<void> started,
  Completer<void> release, {
  String? firstChunk,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    try {
      await utf8.decoder.bind(request).join();
      request.response.headers.contentType = ContentType(
        'text',
        'event-stream',
        charset: 'utf8',
      );
      request.response.bufferOutput = false;
      if (firstChunk != null) {
        for (var i = 0; i < 12; i++) {
          request.response.write(
            'data: ${jsonEncode({
              'id': 'chatcmpl-test',
              'object': 'chat.completion.chunk',
              'created': 1700000000,
              'model': 'test-model',
              'choices': [
                {
                  'index': 0,
                  'delta': {'content': firstChunk},
                  'finish_reason': null,
                },
              ],
            })}\n\n',
          );
          await request.response.flush();
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
      }
      await request.response.flush();
      if (!started.isCompleted) started.complete();
      await release.future;
      await request.response.close();
    } catch (_) {
      if (!started.isCompleted) started.complete();
    }
  });
  return server;
}

const _draftJson =
    '{"title":"Docker","description":"Basics","questions":'
    '[{"prompt":"What is an image?","answer":"A filesystem template"}]}';

void main() {
  test('append topic title falls back to the topic id', () async {
    final cubit = _newCubit(
      settingsRepository: _settingsRepo(),
      appendToTopic: 'missing-topic',
    );
    expect(cubit.appendTopicTitle, 'missing-topic');
    await cubit.close();
  });
  TestWidgetsFlutterBinding.ensureInitialized();

  test('free chat hydrates saved messages and rejects unknown ID', () async {
    final history = ChatHistoryRepository(
      openDatabase: () =>
          databaseFactoryMemory.openDatabase('view-model-history'),
    );
    final chat = await requireSuccess(history.create());
    await history.saveMessages(chat.id, [
      toChatMessage(LlmChatMessage(LlmRole.user, 'Saved prompt')),
      toChatMessage(LlmChatMessage(LlmRole.assistant, 'Saved answer')),
    ]);
    final settings = await _configuredRepo();
    final model = _newCubit(
      settingsRepository: settings,
      historyRepository: history,
      chatId: chat.id,
    );
    await model.loadSettings();

    expect(model.state.messages.map((message) => message.text), [
      'Saved prompt',
      'Saved answer',
    ]);
    unawaited(model.close());

    final missing = _newCubit(
      settingsRepository: settings,
      historyRepository: history,
      chatId: 'unknown',
    );
    await missing.loadSettings();
    expect(missing.state.phase, ChatPhase.error);
    expect(missing.state.historyLoadFailed, isTrue);
    unawaited(missing.close());
  });

  test(
    'free chat persists an interrupted reply before the network responds',
    () async {
      final oldOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = oldOverrides);
      final started = Completer<void>();
      final release = Completer<void>();
      final server = await _pausedServer(started, release);
      addTearDown(() => server.close(force: true));
      final settings = _settingsRepo();
      await settings.save(
        LlmSettings(
          baseUrl: 'http://127.0.0.1:${server.port}/v1',
          model: 'test-model',
          apiKey: 'k',
        ),
      );
      final history = ChatHistoryRepository(
        openDatabase: () =>
            databaseFactoryMemory.openDatabase('pending-history'),
      );
      final chat = await requireSuccess(history.create());
      final model = _newCubit(
        settingsRepository: settings,
        historyRepository: history,
        chatId: chat.id,
      );
      await model.loadSettings();

      var accepted = false;
      final sending = model.send('Question', onAccepted: () => accepted = true);
      await started.future.timeout(const Duration(seconds: 3));
      expect(accepted, isTrue);
      final pending = await requireSuccess(history.loadMessages(chat.id));
      expect(pending.map((m) => m.text), ['Question', '']);
      expect(pending.last.failed, isTrue);
      expect(pending.last.errorKind, LlmErrorKind.interrupted);

      final restored = _newCubit(
        settingsRepository: settings,
        historyRepository: history,
        chatId: chat.id,
      );
      await restored.loadSettings();

      expect(restored.retryPrompt, 'Question');

      unawaited(model.close());
      release.complete();
      await sending.timeout(const Duration(seconds: 3));
      final interrupted = await requireSuccess(history.loadMessages(chat.id));
      expect(interrupted, hasLength(2));
      expect(interrupted.last.errorKind, LlmErrorKind.interrupted);

      await restored.retry().timeout(const Duration(seconds: 3));
      expect(restored.state.messages, hasLength(2));
      expect(restored.state.messages.first.text, 'Question');
      unawaited(restored.close());
    },
  );

  test('leaving during a partial reply saves it as interrupted', () async {
    final oldOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = oldOverrides);
    final started = Completer<void>();
    final release = Completer<void>();
    final server = await _pausedServer(started, release, firstChunk: 'Partial');
    addTearDown(() => server.close(force: true));
    final settings = _settingsRepo();
    await settings.save(
      LlmSettings(
        baseUrl: 'http://127.0.0.1:${server.port}/v1',
        model: 'test-model',
        apiKey: 'k',
      ),
    );
    final history = ChatHistoryRepository(
      openDatabase: () => databaseFactoryMemory.openDatabase('partial-history'),
    );
    final chat = await requireSuccess(history.create());
    final model = _newCubit(
      settingsRepository: settings,
      historyRepository: history,
      chatId: chat.id,
    );
    await model.loadSettings();

    final received = Completer<void>();
    model.stream.listen((_) {
      if (model.state.messages.isNotEmpty &&
          model.state.messages.last.text.startsWith('Partial') &&
          !received.isCompleted) {
        received.complete();
      }
    });

    final sending = model.send('Question');
    await started.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => throw StateError('Server never received request'),
    );
    await received.future.timeout(
      const Duration(seconds: 3),
      onTimeout: () => throw StateError(
        'Reply chunk was not observed: ${model.state.messages.map((m) => '${m.role}: ${m.text} (${m.errorKind})').toList()}',
      ),
    );
    unawaited(model.close());
    release.complete();
    await sending.timeout(const Duration(seconds: 3));
    final saved = await requireSuccess(history.loadMessages(chat.id));
    expect(saved, hasLength(2));
    expect(saved.last.text, startsWith('Partial'));
    expect(saved.last.failed, isTrue);
    expect(saved.last.errorKind, LlmErrorKind.interrupted);
  });

  test(
    'a new send is rejected while the previous reply is persisted',
    () async {
      final oldOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = oldOverrides);
      final started = Completer<void>();
      final release = Completer<void>()..complete();
      final server = await _pausedServer(started, release);
      addTearDown(() => server.close(force: true));
      final settings = _settingsRepo();
      await settings.save(
        LlmSettings(
          baseUrl: 'http://127.0.0.1:${server.port}/v1',
          model: 'test-model',
          apiKey: 'k',
        ),
      );
      final history = _DelayedFinalSaveRepository('delayed-final-save');
      final chat = await requireSuccess(history.create());
      final model = _newCubit(
        settingsRepository: settings,
        historyRepository: history,
        chatId: chat.id,
      );
      addTearDown(model.close);
      await model.loadSettings();

      final sending = model.send('First');
      await history.started.future.timeout(const Duration(seconds: 3));
      expect(model.state.streaming, isTrue);
      await model.send('Second');
      expect(history.writes, 2);
      history.release.complete();
      await sending.timeout(const Duration(seconds: 3));
      expect(
        (await requireSuccess(history.loadMessages(chat.id))).first.text,
        'First',
      );
      expect(await requireSuccess(history.loadMessages(chat.id)), hasLength(2));
    },
  );

  test('an old disposed chat cannot overwrite a newer retry', () async {
    final oldOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = oldOverrides);
    final started = Completer<void>();
    final release = Completer<void>();
    final server = await _pausedServer(started, release, firstChunk: 'Partial');
    addTearDown(() => server.close(force: true));
    final settings = _settingsRepo();
    await settings.save(
      LlmSettings(
        baseUrl: 'http://127.0.0.1:${server.port}/v1',
        model: 'test-model',
        apiKey: 'k',
      ),
    );
    final history = _DelayedInterruptedSaveRepository();
    final chat = await requireSuccess(history.create());
    final first = _newCubit(
      settingsRepository: settings,
      historyRepository: history,
      chatId: chat.id,
    );
    await first.loadSettings();

    final sending = first.send('Question');
    await started.future.timeout(const Duration(seconds: 3));
    unawaited(first.close());
    release.complete();
    await history.started.future.timeout(const Duration(seconds: 3));

    final reopened = _newCubit(
      settingsRepository: settings,
      historyRepository: history,
      chatId: chat.id,
    );
    await reopened.loadSettings();

    expect(reopened.retryPrompt, 'Question');
    await reopened.retry().timeout(const Duration(seconds: 3));
    final current = await requireSuccess(history.loadMessages(chat.id));
    expect(current.last.failed, isFalse);

    history.release.complete();
    await sending.timeout(const Duration(seconds: 3));
    final afterOldSave = await requireSuccess(history.loadMessages(chat.id));
    expect(afterOldSave.last.text, current.last.text);
    expect(afterOldSave.last.failed, current.last.failed);
    unawaited(reopened.close());
  });

  test('failed pre-save does not send or accept the input', () async {
    final history = _FailingChatHistoryRepository();
    final chat = await requireSuccess(history.create());
    final model = _newCubit(
      settingsRepository: await _configuredRepo(),
      historyRepository: history,
      chatId: chat.id,
    );
    addTearDown(model.close);
    await model.loadSettings();

    var accepted = false;

    await model.send('Still editable', onAccepted: () => accepted = true);
    expect(accepted, isFalse);
    expect(model.state.messages, isEmpty);
    expect(model.state.streaming, isFalse);
    expect(model.state.persistenceError, isTrue);
  });

  test('send consumes the stream to the end and fills the history', () async {
    final repo = await _configuredRepo();
    final session = _FakeSession(['Hello|, world']);
    final viewModel = _chatCubit(settingsRepository: repo, session: session);

    await viewModel.loadSettings();
    expect(viewModel.state.phase, ChatPhase.ready);

    expect(viewModel.sessionReady, isTrue);

    await viewModel.send('  question  ');
    expect(viewModel.state.messages, hasLength(2));
    expect(viewModel.state.messages.first.text, 'question');
    expect(viewModel.state.messages.last.text, 'Hello, world');
    expect(viewModel.state.streaming, isFalse);
  });

  test('send ignores reentrant calls while a stream is in flight', () async {
    final repo = await _configuredRepo();
    final controller = StreamController<String>();
    final session = _FakeSession([controller.stream]);
    final viewModel = _chatCubit(settingsRepository: repo, session: session);
    await viewModel.loadSettings();

    final sending = viewModel.send('first');
    expect(viewModel.state.streaming, isTrue);

    await viewModel.send('second');
    expect(session.history, hasLength(2));

    await controller.close();
    await sending;
    expect(viewModel.state.streaming, isFalse);
  });

  test(
    'a stream failure does not crash send and completes streaming',
    () async {
      final repo = await _configuredRepo();
      final session = _FakeSession([Exception('network')]);
      final viewModel = _chatCubit(settingsRepository: repo, session: session);
      await viewModel.loadSettings();

      await viewModel.send('question');
      expect(viewModel.state.messages, hasLength(2));
      expect(viewModel.state.streaming, isFalse);
      // A provider failure is never reported as a history persistence error.
      expect(viewModel.state.persistenceError, isFalse);
    },
  );

  test(
    'a non-exception provider stream error is adapted as a provider failure',
    () async {
      final repo = await _configuredRepo();
      final session = _FakeSession([StateError('provider bug')]);
      final viewModel = _chatCubit(settingsRepository: repo, session: session);
      await viewModel.loadSettings();

      await viewModel.send('question');
      // The session adapter wraps every raw provider stream error into the
      // typed Domain failure, so send completes without a persistence error.
      expect(viewModel.state.messages, hasLength(2));
      expect(viewModel.state.streaming, isFalse);
      expect(viewModel.state.persistenceError, isFalse);
      await viewModel.close();
    },
  );

  test('structured tool proposal uses the existing approval flow', () async {
    final repo = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(
      userTopicsRepository: repo,
      baseTopics: [],
    );
    expect((await catalog.loadSnapshot()).isSuccess, isTrue);
    final session = _ProposalSession(
      topic: TopicDraft('Dart', null, [
        ('What is an isolate?', 'A separate memory heap.'),
      ]),
    );
    final model = _newCubit(
      settingsRepository: await _configuredRepo(),
      catalog: catalog,
      sessionFactory: (_, _) => session,
    );
    addTearDown(model.close);
    await model.loadSettings();

    await model.send('Add a question');
    expect(model.state.draft?.title, 'Dart');
    expect(catalog.topics, isEmpty);
    expect(repo.savedTopics, isEmpty);
    expect(await model.applyDraft(), ChatSaveOutcome.contentAdded);
    expect(
      catalog.topicById(catalog.topics.single.id)?.questions.single.prompt,
      'What is an isolate?',
    );
  });

  test('a topic draft is parsed and added as a new topic', () async {
    final repo = await _configuredRepo();
    final topics = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: topics);
    expect((await catalog.loadSnapshot()).isSuccess, isTrue);
    final session = _FakeSession(['Here is a topic: $_draftJson']);
    final viewModel = _chatCubit(
      settingsRepository: repo,
      catalog: catalog,
      session: session,
    );
    await viewModel.loadSettings();

    await viewModel.send('make a topic');
    expect(viewModel.state.draft?.title, 'Docker');
    expect(viewModel.state.draft?.questions, hasLength(1));

    final outcome = await viewModel.applyDraft();
    expect(outcome, ChatSaveOutcome.contentAdded);
    expect(viewModel.state.draft, isNull);
    expect(topics.savedTopics, hasLength(1));
  });

  test('a clarifying reply instead of a draft drops the stale card', () async {
    final repo = await _configuredRepo();
    final catalog = CatalogRepositoryImpl();
    final session = _FakeSession([_draftJson, 'Clarify: do you mean images?']);
    final viewModel = _chatCubit(
      settingsRepository: repo,
      catalog: catalog,
      session: session,
    );
    await viewModel.loadSettings();

    await viewModel.send('make a topic');
    expect(viewModel.state.draft, isNotNull);

    await viewModel.send('clarify');
    expect(viewModel.state.draft, isNull);
  });

  test('append mode adds questions to the existing topic', () async {
    final repo = await _configuredRepo();
    final topics = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: topics);
    expect((await catalog.loadSnapshot()).isSuccess, isTrue);
    final topicId = catalog.topics.first.id;
    const questionsJson =
        '{"questions":[{"prompt":"What is a pod?","answer":"A group of containers"}]}';
    final session = _FakeSession([questionsJson]);
    final viewModel = _chatCubit(
      settingsRepository: repo,
      catalog: catalog,
      appendToTopic: topicId,
      session: session,
    );
    await viewModel.loadSettings();

    await viewModel.send('add a question');
    expect(viewModel.state.draft?.questions, hasLength(1));
    expect(viewModel.appendTopicTitle, catalog.topics.first.title);

    final outcome = await viewModel.applyDraft();
    expect(outcome, ChatSaveOutcome.contentAdded);
    expect(topics.savedExtra, hasLength(1));
  });

  test('answer-edit tool proposal waits for approval', () async {
    final topics = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: topics);
    expect((await catalog.loadSnapshot()).isSuccess, isTrue);
    final question = catalog.topics.first.questions.first;
    final session = _ProposalSession(
      answer: AnswerUpdate(question.prompt, 'Updated answer'),
    );
    final model = _newCubit(
      settingsRepository: await _configuredRepo(),
      catalog: catalog,
      editQuestionId: question.id,
      sessionFactory: (_, _) => session,
    );
    addTearDown(model.close);
    await model.loadSettings();

    await model.send('Improve the answer');
    expect(model.state.answerUpdate?.answer, 'Updated answer');
    expect(catalog.topics.first.questions.first.answer, question.answer);
    expect(await model.replaceAnswer(), ChatSaveOutcome.answerReplaced);
    expect(catalog.topics.first.questions.first.answer, 'Updated answer');
  });

  test('update_answer shows the edit and replaceAnswer applies it', () async {
    final repo = await _configuredRepo();
    final topics = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: topics);
    expect((await catalog.loadSnapshot()).isSuccess, isTrue);
    final question = catalog.topics.first.questions.first;
    final reply =
        '{"action":"update_answer","prompt":"Refined question",'
        '"answer":"A new answer"}';
    final session = _FakeSession([reply]);
    final viewModel = _chatCubit(
      settingsRepository: repo,
      catalog: catalog,
      editQuestionId: question.id,
      session: session,
    );
    await viewModel.loadSettings();

    await viewModel.send('rewrite the answer');
    expect(viewModel.state.answerUpdate?.prompt, 'Refined question');
    expect(viewModel.state.draft, isNull);

    final outcome = await viewModel.replaceAnswer();
    expect(outcome, ChatSaveOutcome.answerReplaced);
    expect(viewModel.state.answerUpdate, isNull);
    expect(topics.savedOverrides, hasLength(1));
    final updated = catalog
        .topicById(catalog.topics.first.id)!
        .questions
        .firstWhere((q) => q.id == question.id);
    expect(updated.answer, 'A new answer');
  });

  test('applyDraft without a draft and replaceAnswer without an update return null', () async {
    final repo = await _configuredRepo();
    final session = _FakeSession(['Just text']);
    final viewModel = _chatCubit(
      settingsRepository: repo,
      catalog: CatalogRepositoryImpl(),
      session: session,
    );
    await viewModel.loadSettings();

    await viewModel.send('hello');

    expect(await viewModel.applyDraft(), isNull);
    expect(await viewModel.replaceAnswer(), isNull);
  });

  test('unconfigured settings: no session is created', () async {
    final repo = _settingsRepo();
    final session = _FakeSession(['reply']);
    final viewModel = _chatCubit(settingsRepository: repo, session: session);
    await viewModel.loadSettings();

    expect(viewModel.state.phase, ChatPhase.ready);
    expect(viewModel.state.configured, isFalse);

    expect(viewModel.sessionReady, isFalse);
    await viewModel.send('question');
    expect(session.history, isEmpty);
  });

  test(
    'reloadSettings resets the conversation and creates a new session',
    () async {
      final repo = await _configuredRepo();
      var call = 0;
      final first = _FakeSession(['reply 1']);
      final second = _FakeSession(['reply 2']);
      final viewModel = _newCubit(
        settingsRepository: repo,
        sessionFactory: (_, _) => ++call == 1 ? first : second,
      );
      await viewModel.loadSettings();

      await viewModel.send('question');
      expect(viewModel.state.messages, hasLength(2));

      await repo.save(
        const LlmSettings(
          baseUrl: 'https://api.test/v1',
          model: 'new-model',
          apiKey: 'k2',
        ),
      );
      await viewModel.reloadSettings();

      expect(viewModel.state.messages, isEmpty);

      expect(viewModel.sessionReady, isTrue);
      expect((await repo.load()).valueOrNull!.model, 'new-model');
    },
  );

  test('reloadSettings during a stream is deferred until it ends', () async {
    final repo = await _configuredRepo();
    final controller = StreamController<String>();
    final session = _FakeSession([controller.stream]);
    var created = 0;
    final viewModel = _newCubit(
      settingsRepository: repo,
      sessionFactory: (_, _) => created++ == 0 ? session : _FakeSession([]),
    );
    await viewModel.loadSettings();

    final sending = viewModel.send('question');
    await viewModel.reloadSettings();

    expect(viewModel.state.streaming, isTrue);
    expect(viewModel.state.messages, hasLength(2));

    await controller.close();
    await sending;

    expect(viewModel.state.messages, isEmpty);
    expect(viewModel.sessionReady, isTrue);
    expect(viewModel.state.streaming, isFalse);
    await viewModel.close();
  });

  test(
    'dispose during a stream cancels the stream and completes send',
    () async {
      final repo = await _configuredRepo();
      final controller = StreamController<String>();
      final session = _FakeSession([controller.stream]);
      final viewModel = _chatCubit(settingsRepository: repo, session: session);
      await viewModel.loadSettings();

      final sending = viewModel.send('question');
      await Future<void>.delayed(Duration.zero);
      unawaited(viewModel.close());

      await sending.timeout(const Duration(seconds: 2));
      expect(viewModel.isClosed, isTrue);
      await controller.close();
    },
  );

  test(
    'unexpected settings errors are not disguised as storage failures',
    () async {
      final repo = LlmSettingsRepository(storage: _UnexpectedStorage());
      final viewModel = _chatCubit(
        settingsRepository: repo,
        session: _FakeSession(['reply']),
      );
      addTearDown(viewModel.close);

      await expectLater(viewModel.loadSettings(), throwsA(isA<StateError>()));
      expect(viewModel.state.phase, ChatPhase.error);
      expect(viewModel.state.failure, isNull);
    },
  );

  test('a settings read failure yields the error phase', () async {
    final repo = LlmSettingsRepository(storage: _ThrowingStorage());
    final session = _FakeSession(['reply']);
    final viewModel = _chatCubit(settingsRepository: repo, session: session);

    await viewModel.loadSettings();
    expect(viewModel.state.phase, ChatPhase.error);
    expect(viewModel.state.failure, isA<StorageFailure>());
    expect(
      viewModel.state.failure.toString(),
      isNot(contains('secret-sentinel')),
    );

    expect(viewModel.sessionReady, isFalse);
  });
}

class _UnexpectedStorage extends MemorySecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => throw StateError('unexpected bug');
}

class _ThrowingStorage extends MemorySecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => throw PlatformException(
    code: 'storage-read-failed',
    message: 'storage locked secret-sentinel',
  );
}
