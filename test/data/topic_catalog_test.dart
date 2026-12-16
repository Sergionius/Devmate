import 'dart:async';

import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/catalog/data/datasources/question_catalog.dart';
import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_codec_impl.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:flutter_test/flutter_test.dart';

const _catalogCodec = CatalogCodecImpl();

String _exportCatalog(CatalogRepositoryImpl catalog) =>
    _catalogCodec.encodeSnapshot(catalog.exportSnapshot());

Future<void> _importCatalog(
  CatalogRepositoryImpl catalog,
  String source,
) async {
  final result = await catalog.replaceWithImport(
    _catalogCodec.decodeImport(source),
  );
  expect(result.isSuccess, isTrue);
}

Future<void> _mergeCatalog(CatalogRepositoryImpl catalog, String source) async {
  final result = await catalog.mergeImport(_catalogCodec.decodeImport(source));
  expect(result.isSuccess, isTrue);
}

Future<void> _restoreCatalog(
  CatalogRepositoryImpl catalog,
  String source,
) async {
  final result = await catalog.restoreSnapshot(
    _catalogCodec.decodeSnapshot(source),
  );
  expect(result.isSuccess, isTrue);
}

/// Loads a fixture catalog, asserting the typed read succeeded so a broken
/// fixture fails loudly instead of leaving the repository uninitialized.
Future<void> _load(CatalogRepositoryImpl catalog) async {
  expect((await catalog.loadSnapshot()).isSuccess, isTrue);
}

class MemoryUserTopics implements UserTopicsDataSource {
  List<Map<String, dynamic>> stored = [];
  Map<String, List<Map<String, dynamic>>> extraStored = {};

  @override
  Future<List<Map<String, dynamic>>> load() async => stored;

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    stored = topics;
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async =>
      extraStored;

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async {
    extraStored = extra;
  }

  Map<String, dynamic> overridesStored = {};

  @override
  Future<Map<String, dynamic>> loadOverrides() async => overridesStored;

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async {
    overridesStored = overrides;
  }
}

class FailingUserTopics extends MemoryUserTopics {
  bool fail = true;

  void _check() {
    if (fail) throw StateError('Storage unavailable');
  }

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    _check();
    await super.save(topics);
  }

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async {
    _check();
    await super.saveExtra(extra);
  }

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async {
    _check();
    await super.saveOverrides(overrides);
  }
}

class PausedUserTopics extends MemoryUserTopics {
  final gate = Completer<void>();
  final started = Completer<void>();

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    if (topics.isNotEmpty && !gate.isCompleted) {
      if (!started.isCompleted) started.complete();
      await gate.future;
    }
    await super.save(topics);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('reset waits for an in-flight topic save', () async {
    final repo = PausedUserTopics();
    final catalog = CatalogRepositoryImpl(
      userTopicsRepository: repo,
      baseTopics: [],
    );
    await _load(catalog);
    final adding = catalog.createTopic('Temporary', '', []);
    await repo.started.future;
    final resetting = catalog.resetCatalog();
    repo.gate.complete();
    await Future.wait([adding, resetting]);
    expect(catalog.topics, isEmpty);
    expect(repo.stored, isEmpty);
  });

  test('empty manual topic survives reload and JSON export/import', () async {
    final repo = MemoryUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);
    final added = (await catalog.createTopic(
      'Empty',
      'Add questions later',
      [],
    )).valueOrNull!;
    final reloaded = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(reloaded);
    expect(reloaded.topicById(added.id)?.questions, isEmpty);
    final imported = CatalogRepositoryImpl();
    await _importCatalog(imported, _exportCatalog(reloaded));
    expect(imported.topics.last.title, 'Empty');
    expect(imported.topics.last.questions, isEmpty);
  });

  test('parallel topic creations retain both saved topics', () async {
    final repo = MemoryUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);
    final created = await Future.wait([
      catalog.createTopic('First', '', []),
      catalog.createTopic('Second', '', []),
    ]);
    expect(created, everyElement(isA<Success<InterviewTopic>>()));
    expect(repo.stored.map((topic) => topic['title']), ['First', 'Second']);
    final reloaded = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(reloaded);
    expect(reloaded.hasTitle('First'), isTrue);
    expect(reloaded.hasTitle('Second'), isTrue);
  });

  test('failed writes do not change the visible catalog', () async {
    final repo = FailingUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);
    final original = catalog.topics.first;
    await expectLater(catalog.createTopic('New', '', []), throwsStateError);
    expect(catalog.hasTitle('New'), isFalse);
    await expectLater(
      catalog.appendQuestions(original.id, [('New?', 'Answer')]),
      throwsStateError,
    );
    expect(
      catalog.topicById(original.id)!.questions.length,
      original.questions.length,
    );
    await expectLater(
      catalog.editTopic(original.id, 'Changed', ''),
      throwsStateError,
    );
    expect(catalog.topicById(original.id)!.title, original.title);
    await expectLater(
      catalog.editQuestion(original.questions.first.id, 'Changed?', 'Answer'),
      throwsStateError,
    );
    expect(
      catalog.topicById(original.id)!.questions.first.prompt,
      original.questions.first.prompt,
    );
    await expectLater(
      catalog.removeQuestion(original.questions.first.id),
      throwsStateError,
    );
    expect(
      catalog.topicById(original.id)!.questions.length,
      original.questions.length,
    );

    repo.fail = false;
    final userTopic = (await catalog.createTopic('Own', '', [
      ('Own?', 'Answer'),
    ])).valueOrNull!;
    repo.fail = true;
    await expectLater(
      catalog.appendQuestions(userTopic.id, [('Extra?', 'Answer')]),
      throwsStateError,
    );
    await expectLater(
      catalog.editQuestion(userTopic.questions.first.id, 'Changed?', 'Answer'),
      throwsStateError,
    );
    await expectLater(
      catalog.removeQuestion(userTopic.questions.first.id),
      throwsStateError,
    );
    await expectLater(
      catalog.editTopic(userTopic.id, 'Renamed', ''),
      throwsStateError,
    );
    expect(catalog.topicById(userTopic.id)!.title, 'Own');
    expect(catalog.topicById(userTopic.id)!.questions.single.prompt, 'Own?');
    expect(repo.stored.single['title'], 'Own');
  });

  test(
    'English catalog mirrors Russian ids for stable progress and overrides',
    () {
      expect(questionCatalogEn.length, questionCatalogRu.length);
      for (var i = 0; i < questionCatalogRu.length; i++) {
        expect(questionCatalogEn[i].id, questionCatalogRu[i].id);
        expect(
          questionCatalogEn[i].questions.length,
          questionCatalogRu[i].questions.length,
        );
        for (var j = 0; j < questionCatalogRu[i].questions.length; j++) {
          expect(
            questionCatalogEn[i].questions[j].id,
            questionCatalogRu[i].questions[j].id,
          );
          expect(questionCatalogEn[i].questions[j].prompt, isNot(''));
          expect(questionCatalogEn[i].questions[j].answer, isNot(''));
        }
      }
    },
  );

  test('JSON roundtrip replaces catalog, rejects malformed input, reset restores builtins', () async {
    final repo = MemoryUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);
    final original = catalog.topicById('frontend')!;
    expect(
      (await catalog.createTopic('Docker', 'Containers', [
        ('Image?', 'A template.'),
      ])).isSuccess,
      isTrue,
    );
    final json = _exportCatalog(catalog);
    await _importCatalog(catalog, json);
    expect(catalog.topics.length, 11);
    expect(catalog.topics.first.title, 'Frontend');
    expect(
      catalog.topics.first.questions.first.prompt,
      original.questions.first.prompt,
    );
    final before = _exportCatalog(catalog);
    await expectLater(
      _importCatalog(
        catalog,
        '{"version":1,"topics":[{"title":"X","description":"D","questions":[{"prompt":"P"}]}]}',
      ),
      throwsFormatException,
    );
    expect(_exportCatalog(catalog), before);
    expect((await catalog.resetCatalog()).isSuccess, isTrue);
    expect(catalog.topics.length, 10);
    expect(
      catalog.topicById('frontend')!.questions.length,
      original.questions.length,
    );
    expect(repo.stored, isEmpty);
    expect(repo.extraStored, isEmpty);
    expect(repo.overridesStored, isEmpty);
    final reloaded = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(reloaded);
    expect(reloaded.topics.length, 10);
  });

  test('exporting a topic without description imports back fine', () async {
    final catalog = CatalogRepositoryImpl();
    expect(
      (await catalog.createTopic('Docker', '', [
        ('Image?', 'A template.'),
      ])).isSuccess,
      isTrue,
    );
    final json = _exportCatalog(catalog);
    final restored = CatalogRepositoryImpl();
    await _importCatalog(restored, json);
    expect(restored.topics.last.description, isEmpty);
    expect(restored.topics.last.questions.single.prompt, 'Image?');
  });

  test('createTopic builds unique u-prefixed ids and persists', () async {
    final repo = MemoryUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);

    final added = (await catalog.createTopic('Docker', 'Container basics', [
      ('What is an image?', 'A filesystem template.'),
      ('How is a container different from a VM?', 'A shared kernel.'),
    ])).valueOrNull!;

    expect(added.questions.first.id, isNot(added.id));
    expect(catalog.topics.first.id, 'frontend');
    final found = catalog.topicById(added.id)!;
    expect(found.title, 'Docker');
    expect(found.questions, hasLength(2));
    expect(catalog.hasTitle('docker'), isTrue);
    expect(catalog.hasTitle('Frontend'), isTrue);

    final persisted = repo.stored.single;
    expect(persisted['id'], added.id);
    expect((persisted['questions'] as List).length, 2);
  });

  test('load restores topics from the JSON store', () async {
    final repo = MemoryUserTopics();
    repo.stored = [
      {
        'id': 'u123_t0',
        'title': 'SQL',
        'description': 'Queries',
        'questions': [
          {
            'id': 'u123_q0',
            'prompt': 'What is an index?',
            'answer': 'A structure for fast lookups.',
          },
        ],
      },
      {'broken': true},
    ];
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);

    expect(catalog.topicById('u123_t0'), isNotNull);
    final topic = catalog.topicById('u123_t0')!;
    expect(topic.questions.single.prompt, 'What is an index?');
    expect(catalog.hasTitle('sql'), isTrue);
    expect(catalog.hasTitle('No questions'), isFalse);
  });

  test(
    'appendQuestions extends a built-in topic and persists extras',
    () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);
      final before = catalog.topicById('frontend')!;

      expect(
        (await catalog.appendQuestions('frontend', [
          ('A new question?', 'A new answer.'),
          ('Another question?', 'Another answer.'),
        ])).isSuccess,
        isTrue,
      );

      final merged = catalog.topicById('frontend')!;
      expect(merged.questions, hasLength(before.questions.length + 2));
      expect(merged.questions.last.prompt, 'Another question?');

      final ids = merged.questions.map((q) => q.id).toSet();
      expect(ids.length, merged.questions.length);
      expect(ids, containsAll(<String>[...before.questions.map((q) => q.id)]));

      expect(repo.extraStored['frontend'], hasLength(2));

      final second = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(second);
      expect(
        second.topicById('frontend')!.questions,
        hasLength(before.questions.length + 2),
      );
    },
  );

  test(
    'overrides edit built-in questions and topics, and delete questions',
    () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);

      final frontendBefore = catalog.topicById('frontend')!;
      final builtinPrompt = frontendBefore.questions.first.prompt;

      expect(
        (await catalog.editQuestion(
          'fe-1',
          'An edited question',
          'An edited answer',
        )).isSuccess,
        isTrue,
      );
      final frontend = catalog.topicById('frontend')!;
      final edited = frontend.questions.firstWhere((q) => q.id == 'fe-1');
      expect(edited.prompt, 'An edited question');
      expect(edited.answer, 'An edited answer');

      expect(repo.overridesStored['questionEdits'], isNotNull);
      expect(
        // Built-in constant must stay untouched by overrides.
        questionCatalog
            .firstWhere((t) => t.id == 'frontend')
            .questions
            .first
            .prompt,
        builtinPrompt,
      );

      final baseQuestion = questionCatalog
          .firstWhere((t) => t.id == 'frontend')
          .questions
          .firstWhere((q) => q.id == 'fe-1');
      expect(
        (await catalog.editQuestion(
          'fe-1',
          baseQuestion.prompt,
          baseQuestion.answer,
        )).isSuccess,
        isTrue,
      );
      final editsAfter = repo.overridesStored['questionEdits'] as Map?;
      expect(editsAfter?['fe-1'], isNull);

      expect((await catalog.removeQuestion('fe-2')).isSuccess, isTrue);
      final afterDelete = catalog.topicById('frontend')!;
      expect(afterDelete.questions.map((q) => q.id), isNot(contains('fe-2')));
      expect(repo.overridesStored['deletedQuestionIds'], contains('fe-2'));

      expect(
        (await catalog.editTopic(
          'frontend',
          'Frontend (edited)',
          'Updated',
        )).isSuccess,
        isTrue,
      );
      expect(catalog.topicById('frontend')!.title, 'Frontend (edited)');
      expect(repo.overridesStored['topicEdits'], isNotNull);
    },
  );

  test('overrides apply to questions added to a built-in topic', () async {
    final repo = MemoryUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);

    expect(
      (await catalog.appendQuestions('frontend', [
        ('An extra cache question', 'An extra cache answer.'),
      ])).isSuccess,
      isTrue,
    );
    final withExtra = catalog.topicById('frontend')!;
    expect(withExtra.questions.last.prompt, 'An extra cache question');

    expect(
      (await catalog.editQuestion(
        withExtra.questions.last.id,
        'An edited extra question',
        'An edited extra answer.',
      )).isSuccess,
      isTrue,
    );
    final merged = catalog.topicById('frontend')!;
    expect(merged.questions.last.prompt, 'An edited extra question');
    expect(merged.questions.last.answer, 'An edited extra answer.');

    expect(
      (await catalog.removeQuestion(merged.questions.last.id)).isSuccess,
      isTrue,
    );
    final afterDelete = catalog.topicById('frontend')!;
    expect(
      afterDelete.questions.map((q) => q.prompt),
      isNot(contains('An edited extra question')),
    );
  });

  test('editing a user question writes straight into the topic', () async {
    final repo = MemoryUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);
    final created = (await catalog.createTopic('My topic', '', [
      ('Question before the edit', 'Answer before the edit'),
    ])).valueOrNull!;

    expect(
      (await catalog.editQuestion(
        created.questions.first.id,
        'Question after the edit',
        'Answer after the edit',
      )).isSuccess,
      isTrue,
    );

    final stored = repo.stored.single;
    expect(
      (stored['questions'] as List).first['prompt'],
      'Question after the edit',
    );
    final edits = repo.overridesStored['questionEdits'] as Map? ?? {};
    expect(edits, isEmpty);
  });

  test('knownQuestionIds covers catalog questions and extras', () async {
    final repo = MemoryUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);

    final known = catalog.knownQuestionIds;
    expect(known, contains('fe-1'));

    expect(
      (await catalog.appendQuestions('frontend', [
        ('One more', 'Yes'),
      ])).isSuccess,
      isTrue,
    );
    final frontend = catalog.topicById('frontend')!;
    final addedId = frontend.questions.last.id;
    expect(catalog.knownQuestionIds, contains(addedId));
  });

  test('two appends into one topic accumulate without duplicates', () async {
    final repo = MemoryUserTopics();
    final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
    await _load(catalog);

    expect(
      (await catalog.appendQuestions('frontend', [
        ('First pair', 'Answer 1'),
      ])).isSuccess,
      isTrue,
    );
    expect(
      (await catalog.appendQuestions('frontend', [
        ('Second pair', 'Answer 2'),
      ])).isSuccess,
      isTrue,
    );

    final merged = catalog.topicById('frontend')!;
    final prompts = merged.questions.map((q) => q.prompt).toList();
    expect(prompts, contains('First pair'));
    expect(prompts, contains('Second pair'));
    final ids = merged.questions.map((q) => q.id).toSet();
    expect(ids.length, merged.questions.length);
    expect(repo.extraStored['frontend'], hasLength(2));
  });

  test(
    'appendQuestions in a user topic keeps original questions and skips extras',
    () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);
      final created = (await catalog.createTopic('My topic', '', [
        ('Original question', 'Original answer'),
      ])).valueOrNull!;

      expect(
        (await catalog.appendQuestions(created.id, [
          ('Added question', 'Added answer'),
        ])).isSuccess,
        isTrue,
      );

      final topic = catalog.topicById(created.id)!;
      expect(topic.questions, hasLength(2));
      expect(topic.questions.map((q) => q.prompt), [
        'Original question',
        'Added question',
      ]);

      expect(repo.extraStored[created.id], isNull);

      final second = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(second);
      final restored = second.topicById(created.id)!;
      expect(restored.questions.map((q) => q.prompt), [
        'Original question',
        'Added question',
      ]);
    },
  );

  test(
    'addJson appends to built-in, extends user topic and creates new one',
    () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);
      final docker = (await catalog.createTopic('Docker', 'Container basics', [
        ('Original docker question', 'Original docker answer'),
      ])).valueOrNull!;
      expect(
        (await catalog.appendQuestions('frontend', [
          ('Pre-existing extra', 'Pre-existing extra answer'),
        ])).isSuccess,
        isTrue,
      );
      expect(
        (await catalog.editQuestion(
          'fe-1',
          'Edited prompt',
          'Edited answer',
        )).isSuccess,
        isTrue,
      );
      final frontendBefore = catalog.topicById('frontend')!;
      final dockerBefore = catalog.topicById(docker.id)!;

      await _mergeCatalog(
        catalog,
        '{"version":1,"topics":['
        '{"title":"  frontend  ","description":"Ignored","questions":['
        '{"id":"ignored-input-id","prompt":"Appended to built-in","answer":"Yes"}]},'
        '{"title":"docker","description":"Ignored","questions":['
        '{"prompt":"Appended to user topic","answer":"Sure"}]},'
        '{"title":"Kubernetes","description":"Orchestration","questions":['
        '{"prompt":"What is a pod?","answer":"Smallest deployable unit."}]}'
        ']}',
      );

      // Built-in topic extended, all existing ids preserved.
      final frontend = catalog.topicById('frontend')!;
      expect(
        frontend.questions,
        hasLength(frontendBefore.questions.length + 1),
      );
      expect(
        frontend.questions.map((q) => q.id),
        containsAll(frontendBefore.questions.map((q) => q.id)),
      );
      expect(frontend.questions.last.prompt, 'Appended to built-in');

      // User topic extended in place, original id and questions preserved.
      final dockerAfter = catalog.topicById(docker.id)!;
      expect(
        dockerAfter.questions,
        hasLength(dockerBefore.questions.length + 1),
      );
      expect(dockerAfter.questions.first.prompt, 'Original docker question');
      expect(dockerAfter.questions.last.prompt, 'Appended to user topic');

      // New topic created with fresh ids.
      final kubernetes = catalog.topics.firstWhere(
        (t) => t.title == 'Kubernetes',
      );
      expect(kubernetes.description, 'Orchestration');
      expect(kubernetes.questions.single.prompt, 'What is a pod?');
      expect(kubernetes.id, isNot('frontend'));
      expect(kubernetes.questions.single.id, isNot('ignored-input-id'));

      // Extras, overrides and built-in topics stay untouched.
      expect(repo.extraStored['frontend'], hasLength(2));
      expect((repo.overridesStored['questionEdits'] as Map)['fe-1'], isNotNull);
      expect(frontend.questions.first.prompt, 'Edited prompt');
      expect(catalog.topicById('javascript'), isNotNull);

      // Everything survives a reload into a fresh catalog.
      final reloaded = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(reloaded);
      final restoredFrontend = reloaded.topicById('frontend')!;
      expect(
        restoredFrontend.questions,
        hasLength(frontendBefore.questions.length + 1),
      );
      expect(restoredFrontend.questions.first.prompt, 'Edited prompt');
      expect(restoredFrontend.questions.last.prompt, 'Appended to built-in');
      expect(reloaded.topicById(docker.id)!.questions, hasLength(2));
      expect(
        reloaded.topics
            .firstWhere((t) => t.title == 'Kubernetes')
            .questions
            .single
            .prompt,
        'What is a pod?',
      );
    },
  );

  test(
    'addJson handles duplicate titles sequentially against live catalog',
    () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);

      await _mergeCatalog(
        catalog,
        '{"version":1,"topics":['
        '{"title":"Docker","description":"First","questions":['
        '{"prompt":"Q1","answer":"A1"}]},'
        '{"title":"Docker","description":"Second","questions":['
        '{"prompt":"Q2","answer":"A2"}]},'
        '{"title":"frontend","description":"x","questions":['
        '{"prompt":"B1","answer":"BA1"},{"prompt":"B2","answer":"BA2"}]}'
        ']}',
      );

      // First occurrence created the topic, second appended into it.
      expect(catalog.topics.where((t) => t.title == 'Docker'), hasLength(1));
      final docker = catalog.topics.firstWhere((t) => t.title == 'Docker');
      expect(docker.description, 'First');
      expect(docker.questions.map((q) => q.prompt), ['Q1', 'Q2']);

      // Both built-in entries appended to the same visible topic.
      final frontend = catalog.topicById('frontend')!;
      expect(frontend.questions.last.prompt, 'B2');
      expect(repo.extraStored['frontend'], hasLength(2));
    },
  );

  test(
    'addJson rejects invalid JSON without touching catalog or storage',
    () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);
      expect(
        (await catalog.createTopic('Docker', '', [('Q', 'A')])).isSuccess,
        isTrue,
      );
      expect(
        (await catalog.appendQuestions('frontend', [
          ('Extra', 'Extra answer'),
        ])).isSuccess,
        isTrue,
      );
      final beforeExport = _exportCatalog(catalog);
      final beforeStored = List.of(repo.stored);
      final beforeExtra = Map.of(repo.extraStored);
      final beforeOverrides = Map.of(repo.overridesStored);

      await expectLater(
        _mergeCatalog(
          catalog,
          '{"version":1,"topics":[{"title":"X","description":"D","questions":[{"prompt":"P"}]}]}',
        ),
        throwsFormatException,
      );
      await expectLater(
        _mergeCatalog(catalog, 'not json'),
        throwsFormatException,
      );
      await expectLater(
        _mergeCatalog(
          catalog,
          '{"version":2,"topics":[{"title":"X","description":"D","questions":[{"prompt":"P","answer":"A"}]}]}',
        ),
        throwsFormatException,
      );

      expect(_exportCatalog(catalog), beforeExport);
      expect(repo.stored, beforeStored);
      expect(repo.extraStored, beforeExtra);
      expect(repo.overridesStored, beforeOverrides);
      expect(catalog.topics.where((t) => t.title == 'X'), isEmpty);
    },
  );

  group('restoreJson', () {
    const payload =
        '{"version":1,"topics":[{'
        '"id":"topic-1","title":"Docker","description":"Containers",'
        '"questions":[{'
        '"id":"q-image","prompt":"Image?","answer":"A template."'
        '}]}]}';

    test('preserves topic and question IDs so progress stays valid', () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);
      await _restoreCatalog(catalog, payload);
      final topic = catalog.topicById('topic-1');
      expect(topic, isNotNull);
      expect(topic!.title, 'Docker');
      expect(topic.questions.single.id, 'q-image');
      expect(catalog.knownQuestionIds, contains('q-image'));
      // Built-in questions are hidden, only the restored topics remain.
      expect(catalog.topics.length, 1);
    });

    test('persists IDs so a reload keeps them', () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);
      await _restoreCatalog(catalog, payload);
      final reloaded = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(reloaded);
      expect(reloaded.topicById('topic-1')!.questions.single.id, 'q-image');
    });

    test('an empty topics list clears user topics', () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);
      expect(
        (await catalog.createTopic('Docker', '', [
          ('Image?', 'A template.'),
        ])).isSuccess,
        isTrue,
      );
      await _restoreCatalog(catalog, '{"version":1,"topics":[]}');
      expect(catalog.topics.where((topic) => topic.title == 'Docker'), isEmpty);
      expect(repo.stored, isEmpty);
    });

    test('rejects duplicate, empty or missing IDs without changes', () async {
      final repo = MemoryUserTopics();
      final catalog = CatalogRepositoryImpl(userTopicsRepository: repo);
      await _load(catalog);
      await _restoreCatalog(catalog, payload);
      final before = _exportCatalog(catalog);
      final beforeStored = List.of(repo.stored);

      const duplicateTopic =
          '{"version":1,"topics":['
          '{"id":"t1","title":"A","description":"","questions":[]},'
          '{"id":"t1","title":"B","description":"","questions":[]}]}';
      const duplicateQuestion =
          '{"version":1,"topics":['
          '{"id":"t1","title":"A","description":"","questions":['
          '{"id":"q1","prompt":"P","answer":"A"}]},'
          '{"id":"t2","title":"B","description":"","questions":['
          '{"id":"q1","prompt":"P","answer":"A"}]}]}';
      const emptyId =
          '{"version":1,"topics":['
          '{"id":"","title":"A","description":"","questions":[]}]}';
      const missingQuestionId =
          '{"version":1,"topics":['
          '{"id":"t1","title":"A","description":"","questions":['
          '{"prompt":"P","answer":"A"}]}]}';

      for (final source in [
        duplicateTopic,
        duplicateQuestion,
        emptyId,
        missingQuestionId,
      ]) {
        await expectLater(
          _restoreCatalog(catalog, source),
          throwsFormatException,
        );
      }
      expect(_exportCatalog(catalog), before);
      expect(repo.stored, beforeStored);
    });
  });

  test('built-in catalog has 10 topics x 12 questions with unique ids', () {
    final ids = <String>{};
    expect(questionCatalog.length, 10);
    for (final topic in questionCatalog) {
      expect(topic.questions.length, 12);
      for (final question in topic.questions) {
        expect(ids.add(question.id), isTrue);
        expect(question.prompt.trim(), isNotEmpty);
        expect(question.answer.trim(), isNotEmpty);
      }
    }
  });
}
