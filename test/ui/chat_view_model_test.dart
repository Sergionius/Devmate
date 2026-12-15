import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:devmate/data/chat_history_repository.dart';
import 'package:devmate/data/llm_chat_provider.dart';
import 'package:devmate/data/llm_settings.dart';
import 'package:devmate/data/topic_draft.dart';
import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/chat_history/data/repositories/chat_history_access_impl.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

import '../support/legacy_chat_view_model.dart';
import '../support/memory_secure_storage.dart';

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

class _FakeSession extends ChangeNotifier implements ChatSession {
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

LegacyChatViewModel _viewModel({
  required LlmSettingsRepository settingsRepository,
  CatalogRepositoryImpl? catalog,
  String? appendToTopic,
  String? editQuestionId,
  required _FakeSession session,
}) {
  final viewModel = LegacyChatViewModel(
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
  Future<void> saveMessages(String id, List<LlmChatMessage> messages) async {
    throw StateError('Storage unavailable');
  }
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
  Future<void> saveMessages(String id, List<LlmChatMessage> messages) async {
    writes++;
    if (writes == 2) {
      started.complete();
      await release.future;
    }
    await super.saveMessages(id, messages);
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
  Future<bool> saveInterruptedIfPending(
    String id,
    List<LlmChatMessage> messages,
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
  TestWidgetsFlutterBinding.ensureInitialized();

  test('free chat hydrates saved messages and rejects unknown ID', () async {
    final history = ChatHistoryRepository(
      openDatabase: () =>
          databaseFactoryMemory.openDatabase('view-model-history'),
    );
    final chat = await history.create();
    await history.saveMessages(chat.id, [
      LlmChatMessage(LlmRole.user, 'Saved prompt'),
      LlmChatMessage(LlmRole.assistant, 'Saved answer'),
    ]);
    final settings = await _configuredRepo();
    final model = LegacyChatViewModel(
      settingsRepository: settings,
      historyRepository: ChatHistoryAccessImpl(history),
      chatId: chat.id,
    );
    await model.loadSettings();
    model.ensureSession();
    expect(model.messages.map((message) => message.text), [
      'Saved prompt',
      'Saved answer',
    ]);
    model.dispose();

    final missing = LegacyChatViewModel(
      settingsRepository: settings,
      historyRepository: ChatHistoryAccessImpl(history),
      chatId: 'unknown',
    );
    await missing.loadSettings();
    expect(missing.settingsPhase, ChatSettingsPhase.error);
    expect(missing.historyLoadFailed, isTrue);
    missing.dispose();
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
      final chat = await history.create();
      final model = LegacyChatViewModel(
        settingsRepository: settings,
        historyRepository: ChatHistoryAccessImpl(history),
        chatId: chat.id,
      );
      await model.loadSettings();
      model.ensureSession();

      var accepted = false;
      final sending = model.send('Question', onAccepted: () => accepted = true);
      await started.future.timeout(const Duration(seconds: 3));
      expect(accepted, isTrue);
      final pending = await history.loadMessages(chat.id);
      expect(pending.map((m) => m.text), ['Question', '']);
      expect(pending.last.failed, isTrue);
      expect(pending.last.errorKind, LlmErrorKind.interrupted);

      final restored = LegacyChatViewModel(
        settingsRepository: settings,
        historyRepository: ChatHistoryAccessImpl(history),
        chatId: chat.id,
      );
      await restored.loadSettings();
      restored.ensureSession();
      expect(restored.retryPrompt, 'Question');

      model.dispose();
      release.complete();
      await sending.timeout(const Duration(seconds: 3));
      final interrupted = await history.loadMessages(chat.id);
      expect(interrupted, hasLength(2));
      expect(interrupted.last.errorKind, LlmErrorKind.interrupted);

      await restored.retry().timeout(const Duration(seconds: 3));
      expect(restored.messages, hasLength(2));
      expect(restored.messages.first.text, 'Question');
      restored.dispose();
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
    final chat = await history.create();
    final model = LegacyChatViewModel(
      settingsRepository: settings,
      historyRepository: ChatHistoryAccessImpl(history),
      chatId: chat.id,
    );
    await model.loadSettings();
    model.ensureSession();
    final received = Completer<void>();
    model.session!.addListener(() {
      if (model.messages.last.text.startsWith('Partial') &&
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
        'Reply chunk was not observed: ${model.messages.map((m) => '${m.role}: ${m.text} (${m.errorKind})').toList()}',
      ),
    );
    model.dispose();
    release.complete();
    await sending.timeout(const Duration(seconds: 3));
    final saved = await history.loadMessages(chat.id);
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
      final chat = await history.create();
      final model = LegacyChatViewModel(
        settingsRepository: settings,
        historyRepository: ChatHistoryAccessImpl(history),
        chatId: chat.id,
      );
      addTearDown(model.dispose);
      await model.loadSettings();
      model.ensureSession();

      final sending = model.send('First');
      await history.started.future.timeout(const Duration(seconds: 3));
      expect(model.streaming, isTrue);
      await model.send('Second');
      expect(history.writes, 2);
      history.release.complete();
      await sending.timeout(const Duration(seconds: 3));
      expect((await history.loadMessages(chat.id)).first.text, 'First');
      expect(await history.loadMessages(chat.id), hasLength(2));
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
    final chat = await history.create();
    final first = LegacyChatViewModel(
      settingsRepository: settings,
      historyRepository: ChatHistoryAccessImpl(history),
      chatId: chat.id,
    );
    await first.loadSettings();
    first.ensureSession();
    final sending = first.send('Question');
    await started.future.timeout(const Duration(seconds: 3));
    first.dispose();
    release.complete();
    await history.started.future.timeout(const Duration(seconds: 3));

    final reopened = LegacyChatViewModel(
      settingsRepository: settings,
      historyRepository: ChatHistoryAccessImpl(history),
      chatId: chat.id,
    );
    await reopened.loadSettings();
    reopened.ensureSession();
    expect(reopened.retryPrompt, 'Question');
    await reopened.retry().timeout(const Duration(seconds: 3));
    final current = await history.loadMessages(chat.id);
    expect(current.last.failed, isFalse);

    history.release.complete();
    await sending.timeout(const Duration(seconds: 3));
    final afterOldSave = await history.loadMessages(chat.id);
    expect(afterOldSave.last.text, current.last.text);
    expect(afterOldSave.last.failed, current.last.failed);
    reopened.dispose();
  });

  test('failed pre-save does not send or accept the input', () async {
    final history = _FailingChatHistoryRepository();
    final chat = await history.create();
    final model = LegacyChatViewModel(
      settingsRepository: await _configuredRepo(),
      historyRepository: ChatHistoryAccessImpl(history),
      chatId: chat.id,
    );
    addTearDown(model.dispose);
    await model.loadSettings();
    model.ensureSession();
    var accepted = false;

    await model.send('Still editable', onAccepted: () => accepted = true);
    expect(accepted, isFalse);
    expect(model.messages, isEmpty);
    expect(model.streaming, isFalse);
    expect(model.persistenceError, isA<StateError>());
  });

  test('send consumes the stream to the end and fills the history', () async {
    final repo = await _configuredRepo();
    final session = _FakeSession(['Hello|, world']);
    final viewModel = _viewModel(settingsRepository: repo, session: session);

    await viewModel.loadSettings();
    expect(viewModel.settingsPhase, ChatSettingsPhase.ready);
    viewModel.ensureSession();
    expect(viewModel.session, same(session));

    await viewModel.send('  question  ');
    expect(viewModel.messages, hasLength(2));
    expect(viewModel.messages.first.text, 'question');
    expect(viewModel.messages.last.text, 'Hello, world');
    expect(viewModel.streaming, isFalse);
  });

  test('send ignores reentrant calls while a stream is in flight', () async {
    final repo = await _configuredRepo();
    final controller = StreamController<String>();
    final session = _FakeSession([controller.stream]);
    final viewModel = _viewModel(settingsRepository: repo, session: session);
    await viewModel.loadSettings();
    viewModel.ensureSession();

    final sending = viewModel.send('first');
    expect(viewModel.streaming, isTrue);

    await viewModel.send('second');
    expect(session.history, hasLength(2));

    await controller.close();
    await sending;
    expect(viewModel.streaming, isFalse);
  });

  test(
    'a stream failure does not crash send and completes streaming',
    () async {
      final repo = await _configuredRepo();
      final session = _FakeSession([Exception('network')]);
      final viewModel = _viewModel(settingsRepository: repo, session: session);
      await viewModel.loadSettings();
      viewModel.ensureSession();

      await viewModel.send('question');
      expect(viewModel.messages, hasLength(2));
      expect(viewModel.streaming, isFalse);
    },
  );

  test('structured tool proposal uses the existing approval flow', () async {
    final repo = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(
      userTopicsRepository: repo,
      baseTopics: [],
    );
    final session = _ProposalSession(
      topic: const TopicDraft('Dart', null, [
        ('What is an isolate?', 'A separate memory heap.'),
      ]),
    );
    final model = LegacyChatViewModel(
      settingsRepository: await _configuredRepo(),
      catalog: catalog,
      sessionFactory: (_, _) => session,
    );
    addTearDown(model.dispose);
    await model.loadSettings();
    model.ensureSession();
    await model.send('Add a question');
    expect(model.draft?.title, 'Dart');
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
    final session = _FakeSession(['Here is a topic: $_draftJson']);
    final viewModel = _viewModel(
      settingsRepository: repo,
      catalog: catalog,
      session: session,
    );
    await viewModel.loadSettings();
    viewModel.ensureSession();

    await viewModel.send('make a topic');
    expect(viewModel.draft?.title, 'Docker');
    expect(viewModel.draft?.questions, hasLength(1));

    final outcome = await viewModel.applyDraft();
    expect(outcome, ChatSaveOutcome.contentAdded);
    expect(viewModel.draft, isNull);
    expect(topics.savedTopics, hasLength(1));
  });

  test('a clarifying reply instead of a draft drops the stale card', () async {
    final repo = await _configuredRepo();
    final catalog = CatalogRepositoryImpl();
    final session = _FakeSession([_draftJson, 'Clarify: do you mean images?']);
    final viewModel = _viewModel(
      settingsRepository: repo,
      catalog: catalog,
      session: session,
    );
    await viewModel.loadSettings();
    viewModel.ensureSession();

    await viewModel.send('make a topic');
    expect(viewModel.draft, isNotNull);

    await viewModel.send('clarify');
    expect(viewModel.draft, isNull);
  });

  test('append mode adds questions to the existing topic', () async {
    final repo = await _configuredRepo();
    final topics = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: topics);
    final topicId = catalog.topics.first.id;
    const questionsJson =
        '{"questions":[{"prompt":"What is a pod?","answer":"A group of containers"}]}';
    final session = _FakeSession([questionsJson]);
    final viewModel = _viewModel(
      settingsRepository: repo,
      catalog: catalog,
      appendToTopic: topicId,
      session: session,
    );
    await viewModel.loadSettings();
    viewModel.ensureSession();

    await viewModel.send('add a question');
    expect(viewModel.draft?.questions, hasLength(1));
    expect(viewModel.appendTopicTitle, catalog.topics.first.title);

    final outcome = await viewModel.applyDraft();
    expect(outcome, ChatSaveOutcome.contentAdded);
    expect(topics.savedExtra, hasLength(1));
  });

  test('answer-edit tool proposal waits for approval', () async {
    final topics = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: topics);
    final question = catalog.topics.first.questions.first;
    final session = _ProposalSession(
      answer: AnswerUpdate(question.prompt, 'Updated answer'),
    );
    final model = LegacyChatViewModel(
      settingsRepository: await _configuredRepo(),
      catalog: catalog,
      editQuestionId: question.id,
      sessionFactory: (_, _) => session,
    );
    addTearDown(model.dispose);
    await model.loadSettings();
    model.ensureSession();
    await model.send('Improve the answer');
    expect(model.answerUpdate?.answer, 'Updated answer');
    expect(catalog.topics.first.questions.first.answer, question.answer);
    expect(await model.replaceAnswer(), ChatSaveOutcome.answerReplaced);
    expect(catalog.topics.first.questions.first.answer, 'Updated answer');
  });

  test('update_answer shows the edit and replaceAnswer applies it', () async {
    final repo = await _configuredRepo();
    final topics = _MemoryTopicsRepository();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: topics);
    final question = catalog.topics.first.questions.first;
    final reply =
        '{"action":"update_answer","prompt":"Refined question",'
        '"answer":"A new answer"}';
    final session = _FakeSession([reply]);
    final viewModel = _viewModel(
      settingsRepository: repo,
      catalog: catalog,
      editQuestionId: question.id,
      session: session,
    );
    await viewModel.loadSettings();
    viewModel.ensureSession();

    await viewModel.send('rewrite the answer');
    expect(viewModel.answerUpdate?.prompt, 'Refined question');
    expect(viewModel.draft, isNull);

    final outcome = await viewModel.replaceAnswer();
    expect(outcome, ChatSaveOutcome.answerReplaced);
    expect(viewModel.answerUpdate, isNull);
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
    final viewModel = _viewModel(
      settingsRepository: repo,
      catalog: CatalogRepositoryImpl(),
      session: session,
    );
    await viewModel.loadSettings();
    viewModel.ensureSession();
    await viewModel.send('hello');

    expect(await viewModel.applyDraft(), isNull);
    expect(await viewModel.replaceAnswer(), isNull);
  });

  test('unconfigured settings: no session is created', () async {
    final repo = _settingsRepo();
    final session = _FakeSession(['reply']);
    final viewModel = _viewModel(settingsRepository: repo, session: session);
    await viewModel.loadSettings();

    expect(viewModel.settingsPhase, ChatSettingsPhase.ready);
    expect(viewModel.settings?.isConfigured, isFalse);
    viewModel.ensureSession();
    expect(viewModel.session, isNull);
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
      final viewModel = LegacyChatViewModel(
        settingsRepository: repo,
        sessionFactory: (_, _) => ++call == 1 ? first : second,
      );
      await viewModel.loadSettings();
      viewModel.ensureSession();
      await viewModel.send('question');
      expect(viewModel.messages, hasLength(2));

      await repo.save(
        const LlmSettings(
          baseUrl: 'https://api.test/v1',
          model: 'new-model',
          apiKey: 'k2',
        ),
      );
      await viewModel.reloadSettings();

      expect(viewModel.messages, isEmpty);
      viewModel.ensureSession();
      expect(viewModel.session, same(second));
      expect(viewModel.settings?.model, 'new-model');
    },
  );

  test('reloadSettings during a stream is deferred until it ends', () async {
    final repo = await _configuredRepo();
    final controller = StreamController<String>();
    final session = _FakeSession([controller.stream]);
    final viewModel = _viewModel(settingsRepository: repo, session: session);
    await viewModel.loadSettings();
    viewModel.ensureSession();

    final sending = viewModel.send('question');
    await viewModel.reloadSettings();

    expect(viewModel.streaming, isTrue);
    expect(viewModel.messages, hasLength(2));

    await controller.close();
    await sending;

    expect(viewModel.messages, isEmpty);
    expect(viewModel.session, isNull);
    expect(viewModel.streaming, isFalse);
  });

  test(
    'dispose during a stream cancels the stream and completes send',
    () async {
      final repo = await _configuredRepo();
      final controller = StreamController<String>();
      final session = _FakeSession([controller.stream]);
      final viewModel = _viewModel(settingsRepository: repo, session: session);
      await viewModel.loadSettings();
      viewModel.ensureSession();

      final sending = viewModel.send('question');
      viewModel.dispose();

      await sending.timeout(const Duration(seconds: 2));
      expect(viewModel.streaming, isFalse);
      await controller.close();
    },
  );

  test('a settings read failure yields the error phase', () async {
    final repo = LlmSettingsRepository(storage: _ThrowingStorage());
    final session = _FakeSession(['reply']);
    final viewModel = _viewModel(settingsRepository: repo, session: session);

    await viewModel.loadSettings();
    expect(viewModel.settingsPhase, ChatSettingsPhase.error);
    expect(viewModel.settingsError, isA<Exception>());
    viewModel.ensureSession();
    expect(viewModel.session, isNull);
  });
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
  }) async => throw Exception('storage locked');
}
