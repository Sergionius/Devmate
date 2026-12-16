import 'dart:convert';

import '../../domain/entities/catalog_overrides.dart';
import '../../domain/entities/interview_question.dart';
import '../../domain/entities/interview_topic.dart';

/// JSON codec for the persisted [CatalogOverrides] document.
///
/// The encoded shape (`questionEdits`, `deletedQuestionIds`, `topicEdits`)
/// is part of the storage contract and must not change; unknown or
/// malformed entries are ignored, matching the historical decoder.
CatalogOverrides catalogOverridesFromJson(Map<String, dynamic> json) {
  final questionEditsResult = <String, (String, String)>{};
  final deletedQuestionIds = <String>{};
  final topicEditsResult = <String, (String, String)>{};
  final questionEdits = json['questionEdits'];
  if (questionEdits is Map<String, dynamic>) {
    for (final entry in questionEdits.entries) {
      final value = entry.value;
      if (value is Map<String, dynamic> &&
          value['prompt'] is String &&
          value['answer'] is String) {
        questionEditsResult[entry.key] = (
          value['prompt'] as String,
          value['answer'] as String,
        );
      }
    }
  }
  final deleted = json['deletedQuestionIds'];
  if (deleted is List) {
    deletedQuestionIds.addAll([
      for (final id in deleted)
        if (id is String) id,
    ]);
  }
  final topicEdits = json['topicEdits'];
  if (topicEdits is Map<String, dynamic>) {
    for (final entry in topicEdits.entries) {
      final value = entry.value;
      if (value is Map<String, dynamic> &&
          value['title'] is String &&
          value['description'] is String) {
        topicEditsResult[entry.key] = (
          value['title'] as String,
          value['description'] as String,
        );
      }
    }
  }
  return CatalogOverrides(
    questionEdits: questionEditsResult,
    deletedQuestionIds: deletedQuestionIds,
    topicEdits: topicEditsResult,
  );
}

Map<String, dynamic> catalogOverridesToJson(CatalogOverrides overrides) => {
  'questionEdits': {
    for (final entry in overrides.questionEdits.entries)
      entry.key: {'prompt': entry.value.$1, 'answer': entry.value.$2},
  },
  'deletedQuestionIds': [...overrides.deletedQuestionIds],
  'topicEdits': {
    for (final entry in overrides.topicEdits.entries)
      entry.key: {'title': entry.value.$1, 'description': entry.value.$2},
  },
};

typedef ParsedImportQuestion = (String prompt, String answer);
typedef ParsedImportTopic = ({
  String title,
  String description,
  List<ParsedImportQuestion> questions,
});

/// Parses and fully validates an import payload before any catalog change.
/// Accepts the current `version: 1` schema with a non-empty `topics` list;
/// IDs from the input JSON are ignored, callers generate fresh ones.
/// Throws [FormatException] without partial results.
List<ParsedImportTopic> parseImportTopics(String source) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    throw const FormatException('Invalid JSON');
  }
  if (decoded is! Map<String, dynamic> ||
      decoded['version'] != 1 ||
      decoded['topics'] is! List ||
      (decoded['topics'] as List).isEmpty) {
    throw const FormatException(
      'Expected version: 1 and a non-empty topics list',
    );
  }
  final parsed = <ParsedImportTopic>[];
  for (final raw in decoded['topics'] as List) {
    if (raw is! Map<String, dynamic> ||
        raw['title'] is! String ||
        (raw['title'] as String).trim().isEmpty ||
        raw['description'] is! String ||
        raw['questions'] is! List) {
      throw const FormatException('Invalid topic');
    }
    final questions = <ParsedImportQuestion>[];
    for (final q in raw['questions'] as List) {
      if (q is! Map<String, dynamic> ||
          q['prompt'] is! String ||
          (q['prompt'] as String).trim().isEmpty ||
          q['answer'] is! String ||
          (q['answer'] as String).trim().isEmpty) {
        throw const FormatException(
          'Each question must have a prompt and answer',
        );
      }
      questions.add((
        (q['prompt'] as String).trim(),
        (q['answer'] as String).trim(),
      ));
    }
    parsed.add((
      title: (raw['title'] as String).trim(),
      description: raw['description'] as String,
      questions: questions,
    ));
  }
  return parsed;
}

/// Parses a restore payload with the same schema as [parseImportTopics],
/// but keeps topic and question IDs and allows an empty `topics` list.
/// All IDs must be non-empty and unique, otherwise progress keyed by
/// question IDs could silently point at the wrong questions.
/// Throws [FormatException] without partial results.
List<InterviewTopic> parseRestoreTopics(String source) {
  final dynamic decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    throw const FormatException('Invalid JSON');
  }
  if (decoded is! Map<String, dynamic> ||
      decoded['version'] != 1 ||
      decoded['topics'] is! List) {
    throw const FormatException('Expected version: 1 and a topics list');
  }
  final parsed = <InterviewTopic>[];
  final topicIds = <String>{};
  final questionIds = <String>{};
  for (final raw in decoded['topics'] as List) {
    if (raw is! Map<String, dynamic> ||
        raw['id'] is! String ||
        (raw['id'] as String).isEmpty ||
        raw['title'] is! String ||
        (raw['title'] as String).trim().isEmpty ||
        raw['description'] is! String ||
        raw['questions'] is! List) {
      throw const FormatException('Invalid topic');
    }
    final topicId = raw['id'] as String;
    if (!topicIds.add(topicId)) {
      throw FormatException('Duplicate topic ID: $topicId');
    }
    final questions = <InterviewQuestion>[];
    for (final q in raw['questions'] as List) {
      if (q is! Map<String, dynamic> ||
          q['id'] is! String ||
          (q['id'] as String).isEmpty ||
          q['prompt'] is! String ||
          (q['prompt'] as String).trim().isEmpty ||
          q['answer'] is! String ||
          (q['answer'] as String).trim().isEmpty) {
        throw const FormatException(
          'Each question must have an ID, a prompt and an answer',
        );
      }
      final questionId = q['id'] as String;
      if (!questionIds.add(questionId)) {
        throw FormatException('Duplicate question ID: $questionId');
      }
      questions.add(
        InterviewQuestion(
          questionId,
          (q['prompt'] as String).trim(),
          (q['answer'] as String).trim(),
        ),
      );
    }
    parsed.add(
      InterviewTopic(
        topicId,
        (raw['title'] as String).trim(),
        raw['description'] as String,
        questions,
      ),
    );
  }
  return parsed;
}
