import '../../../catalog/domain/entities/interview_topic.dart';

/// Clears the scores of every question of [topic] and keeps the progress of
/// all other questions. Entries for questions missing from [knownIds] (when
/// provided) are dropped as well. Returns the updated score map.
Map<String, int> clearTopicProgress(
  Map<String, int> scores,
  InterviewTopic topic, {
  Set<String>? knownIds,
}) {
  final ids = {for (final question in topic.questions) question.id};
  return {
    for (final entry in scores.entries)
      if (!ids.contains(entry.key) &&
          (knownIds == null || knownIds.contains(entry.key)))
        entry.key: entry.value,
  };
}

/// Removes every score.
Map<String, int> clearAllProgress() => const {};
