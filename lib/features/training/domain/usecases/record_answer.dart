/// XP score for an answer the user knew confidently.
const int knownAnswerScore = 10;

/// XP score for an answer that still needs another review.
const int reviewScore = 5;

/// Whether [value] is a score this application ever persists.
bool isValidScore(int value) =>
    value == knownAnswerScore || value == reviewScore;

/// XP rules for a recorded answer: [reviewScore] for "needs review",
/// [knownAnswerScore] for "knew answer", best score wins — repeating the
/// same answer never earns additional points.
///
/// Entries for questions missing from [knownIds] (when provided) are
/// dropped first, matching how deleted questions leave the progress
/// calculations. Returns the updated score map.
Map<String, int> applyRecordedAnswer(
  Map<String, int> scores,
  String questionId, {
  required bool knewAnswer,
  Set<String>? knownIds,
}) {
  final score = knewAnswer ? knownAnswerScore : reviewScore;
  final current = {
    for (final entry in scores.entries)
      if (knownIds == null || knownIds.contains(entry.key))
        entry.key: entry.value,
  };
  final existing = current[questionId];
  return {
    ...current,
    questionId: existing == null || score > existing ? score : existing,
  };
}
