import 'dart:async';
import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../../domain/entities/catalog_overrides.dart';
import '../../domain/entities/interview_question.dart';
import '../../domain/entities/interview_topic.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../../domain/usecases/compose_catalog.dart';
import '../datasources/question_catalog.dart';
import '../datasources/user_topics_local_datasource.dart';
import '../models/catalog_payloads.dart';
import '../models/user_topic_models.dart';

/// Local implementation of [CatalogRepository].
///
/// Owns the in-memory snapshot: built-in topics (from the generated
/// catalog), user topics, extra questions appended to built-in topics, and
/// overrides of built-in content. Every mutation is enqueued through
/// [_enqueueMutation] so concurrent mutations never interleave: each
/// mutation persists first and only then replaces the in-memory state, so
/// a failed write leaves the visible catalog untouched. After every
/// applied change the [updates] stream fires (replacing the old
/// `ChangeNotifier` notifications) and observers re-read the snapshot.
class CatalogRepositoryImpl implements CatalogRepository {
  CatalogRepositoryImpl({
    UserTopicsDataSource? userTopicsRepository,
    List<InterviewTopic>? baseTopics,
  }) : _userTopics = userTopicsRepository,
       _baseTopics = baseTopics ?? questionCatalog;

  final UserTopicsDataSource? _userTopics;
  final List<InterviewTopic> _baseTopics;
  List<InterviewTopic> _userList = [];
  final Map<String, List<InterviewQuestion>> _extraQuestions = {};
  CatalogOverrides _overrides = CatalogOverrides();
  Future<void> _pendingMutation = Future<void>.value();
  bool _disposed = false;
  Future<void>? _disposeFuture;

  final StreamController<void> _updates = StreamController<void>.broadcast(
    sync: true,
  );

  @override
  Stream<void> get updates => _updates.stream;

  /// Serializes mutations: callers queue behind [_pendingMutation] and
  /// failures never break the queue, so a failing write does not cancel
  /// the mutations scheduled after it.
  Future<T> _enqueueMutation<T>(Future<T> Function() mutation) {
    if (_disposed) {
      return Future<T>.error(StateError('Catalog repository is disposed'));
    }
    final result = _pendingMutation.then((_) => mutation());
    _pendingMutation = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace stackTrace) {},
    );
    return result;
  }

  /// Fires after the in-memory snapshot actually changed; persistence
  /// failures never reach this point.
  void _notify() => _updates.add(null);

  /// Waits for queued mutations and closes the observable stream when the
  /// application container releases this repository.
  Future<void> dispose() => _disposeFuture ??= _dispose();

  Future<void> _dispose() async {
    _disposed = true;
    await _pendingMutation;
    await _updates.close();
  }

  @override
  List<InterviewTopic> get topics => List.unmodifiable(
    composeCatalog(
      baseTopics: _baseTopics,
      userTopics: _userList,
      extraQuestions: _extraQuestions,
      overrides: _overrides,
    ),
  );

  @override
  InterviewTopic? topicById(String id) {
    for (final topic in topics) {
      if (topic.id == id) return topic;
    }
    return null;
  }

  @override
  bool hasTitle(String title) => _visibleTopicByTitle(title) != null;

  InterviewTopic? _visibleTopicByTitle(String title) {
    final clean = title.trim().toLowerCase();
    for (final topic in topics) {
      if (topic.title.toLowerCase() == clean) return topic;
    }
    return null;
  }

  @override
  Set<String> get knownQuestionIds => {
    for (final topic in topics) ...[
      for (final question in topic.questions) question.id,
    ],
  };

  @override
  Future<InterviewTopic> addUserTopic(
    String title,
    String description,
    List<(String prompt, String answer)> questions,
  ) => _enqueueMutation(() async {
    final uniqueTitle = nextUniqueTitle(title, hasTitle);
    final topicId = _uuid.v4();
    final added = InterviewTopic(
      topicId,
      uniqueTitle.trim(),
      description.trim(),
      [
        for (final (prompt, answer) in questions)
          InterviewQuestion(_uuid.v4(), prompt, answer),
      ],
    );
    final updated = [..._userList, added];
    await _persistUserTopics(updated);
    _userList = updated;
    _notify();
    return added;
  });

  @override
  Future<void> addQuestionsToTopic(
    String topicId,
    List<(String prompt, String answer)> questions,
  ) => _enqueueMutation(() async {
    final topic = topicById(topicId);
    if (topic == null) {
      throw ArgumentError.value(topicId, 'topicId', 'Topic not found');
    }
    final appended = [
      for (final (prompt, answer) in questions)
        InterviewQuestion(_uuid.v4(), prompt, answer),
    ];
    final index = _userList.indexWhere((t) => t.id == topicId);
    if (index >= 0) {
      final updated = [..._userList];
      updated[index] = InterviewTopic(
        topic.id,
        topic.title,
        topic.description,
        [...topic.questions, ...appended],
      );
      await _persistUserTopics(updated);
      _userList = updated;
    } else {
      final updated = {
        ..._extraQuestions,
        topicId: [...?_extraQuestions[topicId], ...appended],
      };
      await _persistExtraQuestions(updated);
      _extraQuestions
        ..clear()
        ..addAll(updated);
    }
    _notify();
  });

  @override
  Future<void> updateQuestion(
    String questionId,
    String prompt,
    String answer,
  ) => _enqueueMutation(() async {
    final question = topicById(_questionOwner(questionId))?.questions
        .where((q) => q.id == questionId)
        .firstOrNull;
    if (question == null) {
      throw ArgumentError.value(questionId, 'questionId', 'Question not found');
    }
    final trimmedPrompt = prompt.trim();
    final trimmedAnswer = answer.trim();
    final isBuiltin = _userList.every(
      (topic) => topic.questions.every((q) => q.id != questionId),
    );
    if (isBuiltin) {
      final questionEdits = {..._overrides.questionEdits};
      if (_matchesBuiltin(questionId, trimmedPrompt, trimmedAnswer)) {
        questionEdits.remove(questionId);
      } else {
        questionEdits[questionId] = (trimmedPrompt, trimmedAnswer);
      }
      final updated = CatalogOverrides(
        questionEdits: questionEdits,
        deletedQuestionIds: _overrides.deletedQuestionIds,
        topicEdits: _overrides.topicEdits,
      );
      await _persistOverrides(updated);
      _overrides = updated;
    } else {
      final index = _userList.indexWhere(
        (topic) => topic.questions.any((q) => q.id == questionId),
      );
      final stored = _userList[index];
      final updated = [..._userList];
      updated[index] = InterviewTopic(
        stored.id,
        stored.title,
        stored.description,
        [
          for (final q in stored.questions)
            q.id == questionId
                ? InterviewQuestion(q.id, trimmedPrompt, trimmedAnswer)
                : q,
        ],
      );
      await _persistUserTopics(updated);
      _userList = updated;
    }
    _notify();
  });

  bool _matchesBuiltin(String questionId, String prompt, String answer) {
    for (final topic in _baseTopics) {
      for (final question in topic.questions) {
        if (question.id == questionId) {
          return question.prompt == prompt && question.answer == answer;
        }
      }
    }
    return false;
  }

  @override
  Future<void> deleteQuestion(String questionId) => _enqueueMutation(() async {
    final isBuiltin = _userList.every(
      (topic) => topic.questions.every((q) => q.id != questionId),
    );
    if (isBuiltin) {
      final updated = CatalogOverrides(
        questionEdits: _overrides.questionEdits,
        deletedQuestionIds: {..._overrides.deletedQuestionIds, questionId},
        topicEdits: _overrides.topicEdits,
      );
      await _persistOverrides(updated);
      _overrides = updated;
    } else {
      final index = _userList.indexWhere(
        (topic) => topic.questions.any((q) => q.id == questionId),
      );
      final stored = _userList[index];
      final updated = [..._userList];
      updated[index] = InterviewTopic(
        stored.id,
        stored.title,
        stored.description,
        [
          for (final q in stored.questions)
            if (q.id != questionId) q,
        ],
      );
      await _persistUserTopics(updated);
      _userList = updated;
    }
    _notify();
  });

  @override
  Future<void> updateTopicMeta(
    String topicId,
    String title,
    String description,
  ) => _enqueueMutation(() async {
    final index = _userList.indexWhere((t) => t.id == topicId);
    if (index >= 0) {
      final stored = _userList[index];
      final updated = [..._userList];
      updated[index] = InterviewTopic(
        stored.id,
        title.trim(),
        description.trim(),
        stored.questions,
      );
      await _persistUserTopics(updated);
      _userList = updated;
    } else {
      final updated = CatalogOverrides(
        questionEdits: _overrides.questionEdits,
        deletedQuestionIds: _overrides.deletedQuestionIds,
        topicEdits: {
          ..._overrides.topicEdits,
          topicId: (title.trim(), description.trim()),
        },
      );
      await _persistOverrides(updated);
      _overrides = updated;
    }
    _notify();
  });

  String _questionOwner(String questionId) {
    for (final topic in topics) {
      if (topic.questions.any((q) => q.id == questionId)) return topic.id;
    }
    return questionId;
  }

  Future<void> _persistUserTopics(List<InterviewTopic> topics) async {
    final repository = _userTopics;
    if (repository == null) return;
    await repository.save([
      for (final topic in topics) userTopicToDto(topic).toJson(),
    ]);
  }

  Future<void> _persistExtraQuestions(
    Map<String, List<InterviewQuestion>> extraQuestions,
  ) async {
    final repository = _userTopics;
    if (repository == null) return;
    await repository.saveExtra({
      for (final entry in extraQuestions.entries)
        entry.key: [
          for (final question in entry.value)
            userQuestionToDto(question).toJson(),
        ],
    });
  }

  Future<void> _persistOverrides(CatalogOverrides overrides) async {
    final repository = _userTopics;
    if (repository == null) return;
    await repository.saveOverrides(catalogOverridesToJson(overrides));
  }

  @override
  String exportJson() => const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'topics': [for (final topic in topics) userTopicToDto(topic).toJson()],
  });

  @override
  Future<void> importJson(String source) => _enqueueMutation(() async {
    final parsedTopics = parseImportTopics(source);
    final imported = [
      for (final parsed in parsedTopics)
        InterviewTopic(_uuid.v4(), parsed.title, parsed.description, [
          for (final (prompt, answer) in parsed.questions)
            InterviewQuestion(_uuid.v4(), prompt, answer),
        ]),
    ];
    final repository = _userTopics;
    final overrides = CatalogOverrides(
      deletedQuestionIds: {
        for (final topic in _baseTopics)
          for (final question in topic.questions) question.id,
      },
    );
    if (repository != null) {
      await repository.save([
        for (final topic in imported) userTopicToDto(topic).toJson(),
      ]);
      await repository.saveExtra({});
      await repository.saveOverrides(catalogOverridesToJson(overrides));
    }
    _userList = imported;
    _extraQuestions.clear();
    _overrides = overrides;
    _notify();
  });

  @override
  void validateRestoreJson(String source) => parseRestoreTopics(source);

  @override
  Future<void> restoreJson(String source) => _enqueueMutation(() async {
    final restored = parseRestoreTopics(source);
    final repository = _userTopics;
    final overrides = CatalogOverrides(
      deletedQuestionIds: {
        for (final topic in _baseTopics)
          for (final question in topic.questions) question.id,
      },
    );
    if (repository != null) {
      await repository.save([
        for (final topic in restored) userTopicToDto(topic).toJson(),
      ]);
      await repository.saveExtra({});
      await repository.saveOverrides(catalogOverridesToJson(overrides));
    }
    _userList = restored;
    _extraQuestions.clear();
    _overrides = overrides;
    _notify();
  });

  @override
  Future<void> addJson(String source) async {
    final parsedTopics = parseImportTopics(source);
    for (final parsed in parsedTopics) {
      final existing = _visibleTopicByTitle(parsed.title);
      if (existing == null) {
        await addUserTopic(parsed.title, parsed.description, parsed.questions);
      } else {
        await addQuestionsToTopic(existing.id, parsed.questions);
      }
    }
  }

  @override
  Future<void> reset() => _enqueueMutation(() async {
    final repository = _userTopics;
    if (repository != null) {
      await repository.saveOverrides({});
      await repository.saveExtra({});
      await repository.save([]);
    }
    _userList = [];
    _extraQuestions.clear();
    _overrides = CatalogOverrides();
    _notify();
  });

  @override
  Future<void> load() => _enqueueMutation(() async {
    final repository = _userTopics;
    if (repository == null) return;
    try {
      final loadedTopics = [
        for (final raw in await repository.load())
          if (UserTopicDto.tryParse(raw) case final UserTopicDto dto)
            dto.toEntity(),
      ];
      final loadedExtra = {
        for (final entry in (await repository.loadExtra()).entries)
          entry.key: [
            for (final question in entry.value)
              if (UserQuestionDto.tryParse(question)
                  case final UserQuestionDto dto)
                dto.toEntity(),
          ],
      };
      final loadedOverrides = catalogOverridesFromJson(
        await repository.loadOverrides(),
      );
      _userList = loadedTopics;
      _extraQuestions
        ..clear()
        ..addAll(loadedExtra);
      _overrides = loadedOverrides;
      _notify();
    } on Exception {
      // A read failure must not discard topics already loaded in memory.
    }
  });
}

const _uuid = Uuid();
