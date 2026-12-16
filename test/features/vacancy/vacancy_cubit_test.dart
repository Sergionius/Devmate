import 'dart:async';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/ai_settings/data/repositories/llm_settings_repository.dart';
import 'package:devmate/features/ai_settings/domain/entities/llm_settings.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/chat/data/datasources/llm_chat_provider.dart';
import 'package:devmate/features/chat/data/repositories/chat_reply_parser_impl.dart';
import 'package:devmate/features/vacancy/domain/usecases/generate_vacancy_questions.dart';
import 'package:devmate/features/vacancy/presentation/cubit/vacancy_cubit.dart';
import 'package:devmate/features/vacancy/presentation/cubit/vacancy_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_secure_storage.dart';
import '../../support/test_chat_session.dart';

class _ReplySession extends ChangeNotifier implements TestLegacySession {
  _ReplySession(this.reply);
  final String reply;
  final List<LlmChatMessage> _history = [];

  @override
  List<LlmChatMessage> get history => _history;

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    _history.add(LlmChatMessage(LlmRole.user, prompt));
    _history.add(LlmChatMessage(LlmRole.assistant, reply));
    yield reply;
  }
}

class _GateSession extends ChangeNotifier implements TestLegacySession {
  final started = Completer<void>();
  final release = Completer<void>();
  final _history = <LlmChatMessage>[];

  @override
  List<LlmChatMessage> get history => _history;

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    _history.add(LlmChatMessage(LlmRole.user, prompt));
    _history.add(LlmChatMessage(LlmRole.assistant, ''));
    started.complete();
    await release.future;
    _history.last.text =
        '{"title":"Ignored","questions":'
        '[{"prompt":"Ignored?","answer":"Ignored."}]}';
    yield _history.last.text;
  }
}

class _ErroringSession extends ChangeNotifier implements TestLegacySession {
  final _history = <LlmChatMessage>[];

  @override
  List<LlmChatMessage> get history => _history;

  @override
  Stream<String> sendMessageStream(String prompt, {bool retry = false}) async* {
    _history
      ..add(LlmChatMessage(LlmRole.user, prompt))
      ..add(
        LlmChatMessage(LlmRole.assistant, '')
          ..failed = true
          ..errorKind = LlmErrorKind.connection,
      );
    notifyListeners();
    throw Exception('provider outage');
  }
}

class _FailingCatalog extends CatalogRepositoryImpl {
  @override
  Future<Result<InterviewTopic>> createTopic(
    String title,
    String description,
    List<(String prompt, String answer)> questions,
  ) async => const Failure(StorageFailure.write());
}

void main() {
  late LlmSettingsRepository settings;
  late CatalogRepositoryImpl catalog;
  setUp(() async {
    settings = LlmSettingsRepository(storage: MemorySecureStorage());
    await settings.save(
      const LlmSettings(
        baseUrl: 'https://example.com/v1',
        model: 'test',
        apiKey: 'test',
      ),
    );
    catalog = CatalogRepositoryImpl(
      baseTopics: [
        InterviewTopic('existing', 'Flutter', 'UI', [
          const InterviewQuestion('q0', 'Old?', 'Old answer'),
        ]),
      ],
    );
  });

  test('generates a preview without saving and saves edited questions only on confirmation', () async {
    final model = VacancyCubit(
      settings: settings,
      catalog: catalog,
      catalogEditor: catalog,
      sessionFactory: TestSessionFactory(
        (_, _) => _ReplySession(
          '{"title":"Job prep","description":"Role",'
          '"questions":[{"prompt":"Original?","answer":"Reference."},'
          '{"prompt":"Remove?","answer":"Unused."}]}',
        ),
      ),
      generateQuestions: const GenerateVacancyQuestions(ChatReplyParserImpl()),
    );
    addTearDown(model.close);
    await model.generate('job description', 'instruction');
    expect(model.state.phase, VacancyPhase.preview);
    expect(model.state.questions.clear, throwsUnsupportedError);
    expect(catalog.topics, hasLength(1));
    model.cancelGeneration();
    expect(model.state.phase, VacancyPhase.preview);
    expect(model.state.questions, hasLength(2));
    model.updateQuestion(0, 'Edited?', 'Better reference.');
    model.removeQuestion(1);
    expect(
      (await model.save(title: 'Job prep', description: 'Role')).isSuccess,
      isTrue,
    );
    expect(catalog.topics, hasLength(2));
    expect(catalog.topicById('existing')!.questions, hasLength(1));
    expect(catalog.topics.last.questions.single.prompt, 'Edited?');
  });

  test(
    'disabling AI mid-generation cancels without creating a preview',
    () async {
      final session = _GateSession();
      final model = VacancyCubit(
        settings: settings,
        catalog: catalog,
        catalogEditor: catalog,
        sessionFactory: TestSessionFactory((_, _) => session),
        generateQuestions: const GenerateVacancyQuestions(
          ChatReplyParserImpl(),
        ),
      );
      addTearDown(model.close);
      final generation = model.generate('job', 'instruction');
      await session.started.future;
      model.cancelGeneration();
      session.release.complete();
      await generation;
      expect(model.state.phase, VacancyPhase.idle);
      expect(model.state.draft, isNull);
      expect(model.state.questions, isEmpty);
      expect(catalog.topics, hasLength(1));
    },
  );

  test(
    'unexpected generation errors propagate and release busy state',
    () async {
      final model = VacancyCubit(
        settings: settings,
        catalog: catalog,
        catalogEditor: catalog,
        sessionFactory: TestSessionFactory(
          (_, _) => throw StateError('unexpected factory failure'),
        ),
        generateQuestions: const GenerateVacancyQuestions(
          ChatReplyParserImpl(),
        ),
      );
      addTearDown(model.close);

      await expectLater(
        model.generate('job', 'instruction'),
        throwsA(isA<StateError>()),
      );

      expect(model.state.phase, VacancyPhase.idle);
    },
  );

  test(
    'provider stream failures produce the typed generation failure',
    () async {
      final model = VacancyCubit(
        settings: settings,
        catalog: catalog,
        catalogEditor: catalog,
        sessionFactory: TestSessionFactory((_, _) => _ErroringSession()),
        generateQuestions: const GenerateVacancyQuestions(
          ChatReplyParserImpl(),
        ),
      );
      addTearDown(model.close);

      final result = await model.generate('job', 'instruction');

      expect(result.failureOrNull, isA<VacancyGenerationFailure>());
      expect(model.state.phase, VacancyPhase.idle);
      expect(model.state.error, VacancyFailure.generation);
      expect(model.state.draft, isNull);
      expect(model.state.questions, isEmpty);
    },
  );

  test('missing configuration produces a typed failure', () async {
    final empty = LlmSettingsRepository(storage: MemorySecureStorage());
    await empty.clear();
    final model = VacancyCubit(
      settings: empty,
      catalog: catalog,
      catalogEditor: catalog,
      sessionFactory: TestSessionFactory((_, _) => _ReplySession('unused')),
      generateQuestions: const GenerateVacancyQuestions(ChatReplyParserImpl()),
    );
    addTearDown(model.close);
    await model.generate('job', 'instruction');
    expect(model.state.phase, VacancyPhase.idle);
    expect(model.state.error, VacancyFailure.notConfigured);
  });

  test('save failure preserves the editable preview', () async {
    final failingCatalog = _FailingCatalog();
    final model = VacancyCubit(
      settings: settings,
      catalog: failingCatalog,
      catalogEditor: failingCatalog,
      sessionFactory: TestSessionFactory(
        (_, _) => _ReplySession(
          '{"title":"Job","questions":[{"prompt":"Q?","answer":"A"}]}',
        ),
      ),
      generateQuestions: const GenerateVacancyQuestions(ChatReplyParserImpl()),
    );
    addTearDown(model.close);
    await model.generate('job', 'instruction');
    expect((await model.save(title: 'Job')).isFailure, isTrue);
    expect(model.state.phase, VacancyPhase.preview);
    expect(model.state.error, VacancyFailure.save);
    expect(model.state.questions.single.$1, 'Q?');
  });

  test(
    'can append to existing topic and invalid output preserves input for retry',
    () async {
      var reply = 'not json';
      final model = VacancyCubit(
        settings: settings,
        catalog: catalog,
        catalogEditor: catalog,
        sessionFactory: TestSessionFactory((_, _) => _ReplySession(reply)),
        generateQuestions: const GenerateVacancyQuestions(
          ChatReplyParserImpl(),
        ),
      );
      addTearDown(model.close);
      final invalidResult = await model.generate('job', 'instruction');
      expect(invalidResult.failureOrNull, isA<VacancyGenerationFailure>());
      expect(model.state.phase, VacancyPhase.idle);
      expect(model.state.error, VacancyFailure.invalidReply);
      reply = '{"questions":[{"prompt":"New?","answer":"Yes."}]}';
      await model.generate('job', 'instruction');
      expect(model.state.phase, VacancyPhase.preview);
      expect((await model.save(topicId: 'existing')).isSuccess, isTrue);
      expect(catalog.topicById('existing')!.questions, hasLength(2));
    },
  );

  test(
    'catalog changes are published as selectable destination topics',
    () async {
      final model = VacancyCubit(
        settings: settings,
        catalog: catalog,
        catalogEditor: catalog,
        sessionFactory: TestSessionFactory((_, _) => _ReplySession('unused')),
        generateQuestions: const GenerateVacancyQuestions(
          ChatReplyParserImpl(),
        ),
      );
      addTearDown(model.close);

      final topic = (await catalog.createTopic(
        'New destination',
        '',
        const [],
      )).valueOrNull!;

      expect(model.state.topics.map((item) => item.id), contains(topic.id));
    },
  );
}
