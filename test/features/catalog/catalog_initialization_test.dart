import 'dart:async';
import 'dart:convert';

import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/catalog/data/datasources/user_topics_local_datasource.dart';
import 'package:devmate/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:devmate/features/catalog/domain/entities/catalog_import.dart';
import 'package:devmate/features/catalog/domain/entities/catalog_snapshot.dart';
import 'package:devmate/features/catalog/domain/entities/interview_question.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Minimal built-in catalog so the composed snapshot always has a stable
/// built-in part next to the persisted user data.
final List<InterviewTopic> _baseTopics = [
  InterviewTopic('b1', 'Built-in', 'Built-in topic', [
    const InterviewQuestion('b1-q1', 'Built in?', 'Yes'),
  ]),
];

Map<String, dynamic> _storedTopic(String id, String title) => {
  'id': id,
  'title': title,
  'description': 'Persisted topic',
  'questions': [
    {'id': '$id-q1', 'prompt': 'Persisted?', 'answer': 'Yes answer'},
  ],
};

/// The storage stage a controlled read failure applies to.
enum Stage { topics, extra, overrides }

/// Controlled datasource double: its storage content survives failed
/// initialization attempts, and every read stage can fail, be delayed, or
/// present corrupted data independently.
class _ControlledStorage implements UserTopicsDataSource {
  _ControlledStorage({
    List<Map<String, dynamic>> topics = const [],
    Map<String, List<Map<String, dynamic>>> extra = const {},
    Map<String, dynamic> overrides = const {},
  }) : _topics = List.of(topics),
       _extra = Map.of(extra),
       _overrides = Map.of(overrides);

  final List<Map<String, dynamic>> _topics;
  final Map<String, List<Map<String, dynamic>>> _extra;
  final Map<String, dynamic> _overrides;

  /// When non-null, the corresponding read stage throws this object.
  Object? topicsReadError;
  Object? extraReadError;
  Object? overridesReadError;

  /// When set, [load] waits for the gate before returning, simulating a
  /// delayed initialization.
  Completer<void>? loadGate;

  int loadCalls = 0;
  int saveCalls = 0;

  /// Makes the given read stage throw [error].
  void failReadAt(Stage stage, Object error) => switch (stage) {
    Stage.topics => topicsReadError = error,
    Stage.extra => extraReadError = error,
    Stage.overrides => overridesReadError = error,
  };

  @override
  Future<List<Map<String, dynamic>>> load() async {
    loadCalls++;
    final error = topicsReadError;
    if (error != null) throw error;
    final gate = loadGate;
    if (gate != null) await gate.future;
    return List.unmodifiable(_topics);
  }

  @override
  Future<void> save(List<Map<String, dynamic>> topics) async {
    saveCalls++;
    _topics
      ..clear()
      ..addAll(topics);
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> loadExtra() async {
    final error = extraReadError;
    if (error != null) throw error;
    return Map.unmodifiable(_extra);
  }

  @override
  Future<void> saveExtra(Map<String, List<Map<String, dynamic>>> extra) async {
    saveCalls++;
    _extra
      ..clear()
      ..addAll(extra);
  }

  @override
  Future<Map<String, dynamic>> loadOverrides() async {
    final error = overridesReadError;
    if (error != null) throw error;
    return Map.unmodifiable(_overrides);
  }

  @override
  Future<void> saveOverrides(Map<String, dynamic> overrides) async {
    saveCalls++;
    _overrides
      ..clear()
      ..addAll(overrides);
  }
}

/// A persisted preloaded store: user topics, extra questions, and overrides
/// exactly as previous application versions may have written them.
_ControlledStorage _persistedStore() => _ControlledStorage(
  topics: [_storedTopic('u1', 'Persisted')],
  extra: {
    'b1': [
      {'id': 'x1', 'prompt': 'Extra?', 'answer': 'Extra answer'},
    ],
  },
  overrides: {
    'questionEdits': {
      'b1-q1': {'prompt': 'Edited?', 'answer': 'Edited'},
    },
    'deletedQuestionIds': ['b1-q2'],
    'topicEdits': {
      'b1': {'title': 'Renamed', 'description': 'Edited'},
    },
  },
);

AppFailureCode _codeOf(Result<void> result) => result.failureOrNull!.code;

/// Value fingerprint of a snapshot: composed topics are rebuilt per access,
/// so snapshot preservation is compared by content, not by identity.
String _fingerprint(CatalogSnapshot snapshot) => [
  for (final topic in snapshot.topics)
    '${topic.id}:${topic.title}:[${topic.questions.map((question) => '${question.id}=${question.prompt}').join('|')}]',
].join(',');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('persistent repository initialization barrier', () {
    test(
      'delays initialization: queued mutations run after the load completes',
      () async {
        final storage = _ControlledStorage(
          topics: [_storedTopic('u1', 'User')],
        );
        final catalog = CatalogRepositoryImpl(
          userTopicsRepository: storage,
          baseTopics: _baseTopics,
        );
        final gate = Completer<void>();
        storage.loadGate = gate;

        final loading = catalog.loadSnapshot();
        final creating = catalog.createTopic('Queued', '', []);

        // The mutation waits behind the gated load: nothing is persisted
        // while initialization is still reading storage.
        await Future<void>.delayed(Duration.zero);
        expect(storage.saveCalls, 0);
        expect(storage.loadCalls, 1);

        gate.complete();
        expect((await loading).isSuccess, isTrue);
        final created = await creating;
        expect(created.isSuccess, isTrue);
        expect(storage.loadCalls, 1);
        expect(storage.saveCalls, 1);
        expect(
          storage._topics.map((topic) => topic['title']),
          containsAll(['User', 'Queued']),
        );
        expect(catalog.initialization, CatalogInitialization.loaded);
        await catalog.dispose();
      },
    );

    test('read failure at every storage stage fails initialization', () async {
      for (final stage in Stage.values) {
        final storage = _persistedStore()
          ..failReadAt(stage, Exception('storage locked'));
        final catalog = CatalogRepositoryImpl(
          userTopicsRepository: storage,
          baseTopics: _baseTopics,
        );

        final result = await catalog.loadSnapshot();

        // Inaccessible storage is never a successful empty read.
        expect(result.isFailure, isTrue, reason: '${stage.name} read');
        expect(_codeOf(result), AppFailureCode.storageRead, reason: stage.name);
        expect(catalog.initialization, CatalogInitialization.failed);
        expect(catalog.topics.map((topic) => topic.id), [
          'b1',
        ], reason: 'an unread catalog must not publish persisted user data');

        // Mutations are rejected while storage is unread, and nothing is
        // written: the persisted content stays untouched.
        final mutation = await catalog.createTopic('Blocked', '', []);
        expect(_codeOf(mutation), AppFailureCode.storageUnavailable);
        expect(storage.saveCalls, 0);
        expect(storage._topics.single['title'], 'Persisted');
        expect(storage._extra.keys, ['b1']);
        expect(storage._overrides, isNotEmpty);
        await catalog.dispose();
      }
    });

    test(
      'corrupted documents fail initialization as malformed, not empty',
      () async {
        for (final stage in Stage.values) {
          final storage = _persistedStore()
            ..failReadAt(stage, const FormatException('undecodable'));
          final catalog = CatalogRepositoryImpl(
            userTopicsRepository: storage,
            baseTopics: _baseTopics,
          );

          final result = await catalog.loadSnapshot();

          // Corruption is a distinct typed failure, never a successful
          // read of an empty user catalog.
          expect(result.isFailure, isTrue, reason: '${stage.name} read');
          expect(_codeOf(result), AppFailureCode.validation);
          expect(catalog.initialization, CatalogInitialization.failed);
          expect(storage.saveCalls, 0, reason: 'corruption must not overwrite');
          expect(storage._topics.single['title'], 'Persisted');
          await catalog.dispose();
        }
      },
    );

    test('queued mutations fail closed after failed initialization and a retry unlocks them', () async {
      final storage = _persistedStore()
        ..failReadAt(Stage.topics, Exception('x'));
      final catalog = CatalogRepositoryImpl(
        userTopicsRepository: storage,
        baseTopics: _baseTopics,
      );

      final first = await catalog.createTopic('Before failure', '', []);
      expect(_codeOf(first), AppFailureCode.storageUnavailable);
      expect((await catalog.loadSnapshot()).isFailure, isTrue);

      // The queue survives the failed initialization and the barrier
      // still holds for mutations scheduled after the failure.
      final second = await catalog.createTopic('After failure', '', []);
      expect(_codeOf(second), AppFailureCode.storageUnavailable);

      // Explicit retry: a fresh read after the storage recovers.
      storage.topicsReadError = null;
      expect((await catalog.loadSnapshot()).isSuccess, isTrue);
      expect(catalog.initialization, CatalogInitialization.loaded);
      expect(catalog.topicById('u1'), isNotNull);

      final third = await catalog.createTopic('After retry', '', []);
      expect(third.isSuccess, isTrue);
      expect(
        storage._topics.map((topic) => topic['title']),
        containsAll(['Persisted', 'After retry']),
      );
      await catalog.dispose();
    });

    test('a failed refresh preserves the previous snapshot and keeps mutations working', () async {
      final storage = _persistedStore();
      final catalog = CatalogRepositoryImpl(
        userTopicsRepository: storage,
        baseTopics: _baseTopics,
      );
      expect((await catalog.loadSnapshot()).isSuccess, isTrue);
      final before = catalog.exportSnapshot();

      // The refresh fails, but the catalog was loaded successfully once.
      storage.failReadAt(Stage.topics, Exception('temporary outage'));
      final refresh = await catalog.loadSnapshot();
      expect(_codeOf(refresh), AppFailureCode.storageRead);
      expect(catalog.initialization, CatalogInitialization.loaded);
      expect(_fingerprint(catalog.exportSnapshot()), _fingerprint(before));
      expect(catalog.topicById('u1'), isNotNull);

      // Mutations keep working; only the stale read failed.
      storage.topicsReadError = null;
      final created = await catalog.createTopic(
        'After refresh failure',
        '',
        [],
      );
      expect(created.isSuccess, isTrue);
      expect(catalog.topicById('u1'), isNotNull);
      await catalog.dispose();
    });

    test(
      'unsuccessful initialization leaves persisted storage untouched',
      () async {
        final storage = _persistedStore()
          ..failReadAt(Stage.extra, Exception('locked'))
          ..failReadAt(Stage.overrides, Exception('locked'));
        final catalog = CatalogRepositoryImpl(
          userTopicsRepository: storage,
          baseTopics: _baseTopics,
        );

        expect((await catalog.loadSnapshot()).isFailure, isTrue);

        // Nothing was written: topics, extras, and overrides are exactly as
        // persisted before the attempt.
        expect(storage.saveCalls, 0);
        expect(storage._topics.single['id'], 'u1');
        expect(storage._extra['b1'], hasLength(1));
        expect(storage._overrides['questionEdits'], isNotEmpty);
        expect(storage._overrides['deletedQuestionIds'], ['b1-q2']);
        expect(storage._overrides['topicEdits'], isNotEmpty);
        await catalog.dispose();
      },
    );

    test(
      'overlapping initialization attempts serialize into consistent snapshots',
      () async {
        final storage = _ControlledStorage(
          topics: [_storedTopic('u1', 'First'), _storedTopic('u2', 'Second')],
        );
        final catalog = CatalogRepositoryImpl(
          userTopicsRepository: storage,
          baseTopics: _baseTopics,
        );
        final gate = Completer<void>();
        storage.loadGate = gate;

        final first = catalog.loadSnapshot();
        final second = catalog.loadSnapshot();
        await Future<void>.delayed(Duration.zero);
        expect(storage.loadCalls, 1, reason: 'attempts wait behind the queue');

        gate.complete();
        expect((await first).isSuccess, isTrue);
        expect((await second).isSuccess, isTrue);
        expect(storage.loadCalls, 2);
        expect(catalog.initialization, CatalogInitialization.loaded);
        expect(
          catalog.topics.map((topic) => topic.title),
          containsAll(['First', 'Second']),
        );
        await catalog.dispose();
      },
    );

    test(
      'uninitialized catalogs reject mutations, transfers, resets, and export',
      () async {
        final storage = _persistedStore();
        final catalog = CatalogRepositoryImpl(
          userTopicsRepository: storage,
          baseTopics: _baseTopics,
        );
        final emptyImport = CatalogImport.fromSnapshot(
          CatalogSnapshot(const []),
        );
        final emptySnapshot = CatalogSnapshot(const []);

        // Exporting would silently back up built-in topics only.
        expect(catalog.exportSnapshot, throwsException);

        // Legacy mutation entry points reject with an exception.
        await expectLater(
          catalog.addUserTopic('Blocked', '', []),
          throwsException,
        );
        await expectLater(catalog.reset(), throwsException);

        // Typed operations reject with an unavailable storage failure.
        expect(
          _codeOf(await catalog.replaceWithImport(emptyImport)),
          AppFailureCode.storageUnavailable,
        );
        expect(
          _codeOf(await catalog.restoreSnapshot(emptySnapshot)),
          AppFailureCode.storageUnavailable,
        );
        expect(
          _codeOf(await catalog.mergeImport(emptyImport)),
          AppFailureCode.storageUnavailable,
        );
        expect(
          _codeOf(await catalog.resetCatalog()),
          AppFailureCode.storageUnavailable,
        );
        expect(storage.saveCalls, 0);

        // A failed initialization keeps the same protection.
        storage.failReadAt(Stage.topics, Exception('locked'));
        await catalog.loadSnapshot();
        expect(catalog.exportSnapshot, throwsException);
        await catalog.dispose();
      },
    );
  });

  group('in-memory repositories keep existing behavior', () {
    test('mutations, export, and reset need no initialization', () async {
      final catalog = CatalogRepositoryImpl(baseTopics: _baseTopics);
      expect(catalog.initialization, CatalogInitialization.loaded);

      final created = await catalog.createTopic('Immediate', '', []);
      expect(created.isSuccess, isTrue);
      expect(catalog.exportSnapshot().topics.last.title, 'Immediate');
      expect((await catalog.resetCatalog()).isSuccess, isTrue);
      await catalog.dispose();
    });
  });

  group('real datasource read distinctions', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({});
    });

    test('an absent record is a legitimate empty user catalog', () async {
      final datasource = LocalUserTopicsDataSource();
      expect(await datasource.load(), isEmpty);
      expect(await datasource.loadExtra(), isEmpty);
      expect(await datasource.loadOverrides(), isEmpty);

      final catalog = CatalogRepositoryImpl(
        userTopicsRepository: datasource,
        baseTopics: _baseTopics,
      );
      expect((await catalog.loadSnapshot()).isSuccess, isTrue);
      expect(catalog.initialization, CatalogInitialization.loaded);
      expect((await catalog.createTopic('First', '', [])).isSuccess, isTrue);
      await catalog.dispose();
    });

    test(
      'undecodable and wrongly shaped documents surface corruption',
      () async {
        const documents = <String, Map<String, String>>{
          'devmate.user_topics.v1': {
            '{not json': 'undecodable topics document',
            '{"a": 1}': 'topics document that is not a list',
          },
          'devmate.user_questions.v1': {
            '{broken': 'undecodable extras document',
            '["flat"]': 'extras document that is not an object',
          },
          'devmate.catalog_overrides.v1': {
            'nope': 'undecodable overrides document',
            '[1, 2]': 'overrides document that is not an object',
          },
        };
        for (final MapEntry(key: key, value: cases) in documents.entries) {
          for (final MapEntry(key: raw, value: reason) in cases.entries) {
            SharedPreferencesAsyncPlatform.instance =
                InMemorySharedPreferencesAsync.withData({key: raw});
            final datasource = LocalUserTopicsDataSource();
            await expectLater(
              switch (key) {
                'devmate.user_topics.v1' => datasource.load(),
                'devmate.user_questions.v1' => datasource.loadExtra(),
                _ => datasource.loadOverrides(),
              },
              throwsFormatException,
              reason: '$reason in $key must be distinguishable from empty',
            );

            // Through the repository this is a failed initialization with
            // a typed validation failure, and storage stays untouched.
            SharedPreferencesAsyncPlatform.instance =
                InMemorySharedPreferencesAsync.withData({key: raw});
            final catalog = CatalogRepositoryImpl(
              userTopicsRepository: LocalUserTopicsDataSource(),
              baseTopics: _baseTopics,
            );
            final result = await catalog.loadSnapshot();
            expect(_codeOf(result), AppFailureCode.validation, reason: reason);
            expect(catalog.initialization, CatalogInitialization.failed);
            await catalog.dispose();
          }
        }
      },
    );

    test(
      'individually invalid entries stay tolerant (legacy compatibility)',
      () async {
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'devmate.user_topics.v1': jsonEncode([
                _storedTopic('u1', 'Valid'),
                {'broken': true},
              ]),
              'devmate.user_questions.v1': jsonEncode({
                'b1': [
                  {'id': 'x1', 'prompt': 'Extra?', 'answer': 'Extra answer'},
                  'not-a-map',
                ],
                'orphan': 'not-a-list',
              }),
              'devmate.catalog_overrides.v1': jsonEncode({
                'questionEdits': {
                  'b1-q1': {'prompt': 'Edited?', 'answer': 'Edited'},
                  'bad': 'skip-me',
                },
                'deletedQuestionIds': ['b1-q2', 42],
              }),
            });

        final datasource = LocalUserTopicsDataSource();
        // The datasource stays entry-tolerant: it returns every decodable
        // JSON map; invalid entries are skipped by the Data models.
        final topics = await datasource.load();
        expect(topics, hasLength(2));
        expect(topics.first['id'], 'u1');

        final extra = await datasource.loadExtra();
        expect(extra.keys, ['b1']);
        expect(extra['b1'], hasLength(1));

        final overrides = await datasource.loadOverrides();
        expect(overrides['questionEdits'], isA<Map>());
        // The raw document is passed through; invalid deleted-id entries
        // are skipped by the overrides model, not by storage.
        expect(overrides['deletedQuestionIds'], ['b1-q2', 42]);

        // A repository load over this tolerant document succeeds: the
        // broken topic entry is skipped at the model layer.
        final catalog = CatalogRepositoryImpl(
          userTopicsRepository: datasource,
          baseTopics: _baseTopics,
        );
        expect((await catalog.loadSnapshot()).isSuccess, isTrue);
        expect(catalog.initialization, CatalogInitialization.loaded);
        expect(catalog.topics.map((topic) => topic.id), ['b1', 'u1']);
        expect(catalog.topicById('u1')!.questions.single.prompt, 'Persisted?');
        await catalog.dispose();
      },
    );
  });
}
