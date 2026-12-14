import '../entities/catalog_overrides.dart';
import '../entities/interview_question.dart';
import '../entities/interview_topic.dart';

/// Composition rules of the visible catalog.
///
/// The visible catalog is derived, never stored: built-in topics and user
/// topics provide the base list, extra questions are appended to their
/// topics, overrides edit or hide built-in content, and empty built-in
/// topics disappear only when neither base questions nor extras remain.

/// Merges the stored parts into the visible catalog snapshot.
List<InterviewTopic> composeCatalog({
  required List<InterviewTopic> baseTopics,
  required List<InterviewTopic> userTopics,
  required Map<String, List<InterviewQuestion>> extraQuestions,
  required CatalogOverrides overrides,
}) => [
  for (final topic in baseTopics)
    if (topic.questions.any(
          (q) => !overrides.deletedQuestionIds.contains(q.id),
        ) ||
        (extraQuestions[topic.id]?.isNotEmpty ?? false))
      applyOverrides(
        appendExtraQuestions(topic, extraQuestions[topic.id]),
        overrides,
      ),
  ...[
    for (final topic in userTopics)
      applyOverrides(
        appendExtraQuestions(topic, extraQuestions[topic.id]),
        overrides,
      ),
  ],
];

/// Applies user overrides to a single topic: deleted questions disappear,
/// edited questions and topic metadata are replaced.
InterviewTopic applyOverrides(
  InterviewTopic topic,
  CatalogOverrides overrides,
) {
  final topicEdit = overrides.topicEdits[topic.id];
  final questions = [
    for (final question in topic.questions)
      if (!overrides.deletedQuestionIds.contains(question.id))
        overrides.questionEdits.containsKey(question.id)
            ? InterviewQuestion(
                question.id,
                overrides.questionEdits[question.id]!.$1,
                overrides.questionEdits[question.id]!.$2,
              )
            : question,
  ];
  return InterviewTopic(
    topic.id,
    topicEdit?.$1 ?? topic.title,
    topicEdit?.$2 ?? topic.description,
    questions,
  );
}

/// Appends user-added questions to a built-in or user topic copy.
InterviewTopic appendExtraQuestions(
  InterviewTopic topic,
  List<InterviewQuestion>? extra,
) {
  if (extra == null || extra.isEmpty) return topic;
  return InterviewTopic(topic.id, topic.title, topic.description, [
    ...topic.questions,
    ...extra,
  ]);
}

/// Returns [title] itself when it does not clash with [exists], otherwise a
/// numbered variant (`Title (2)`, `Title (3)`, ...) matching the historical
/// duplicate-title handling of manual topic creation.
String nextUniqueTitle(String title, bool Function(String title) exists) {
  final clean = title.trim();
  if (!exists(clean)) return clean;
  var n = 2;
  while (exists('$clean ($n)')) {
    n += 1;
  }
  return '$clean ($n)';
}
