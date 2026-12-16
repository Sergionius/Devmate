import 'record_answer.dart';

/// Drops entries for questions missing from [knownIds] (when provided) and
/// entries whose value is not a persisted score (5 or 10). Returns the
/// sanitized score map.
Map<String, int> sanitizeRestoredScores(
  Map<String, int> raw, {
  Set<String>? knownIds,
}) => {
  for (final entry in raw.entries)
    if ((knownIds == null || knownIds.contains(entry.key)) &&
        isValidScore(entry.value))
      entry.key: entry.value,
};

/// Question-level progress merge: the better score wins per question,
/// matching how repeated answers are scored.
Map<String, int> mergeScores(
  Map<String, int> current,
  Map<String, int> incoming,
) {
  final merged = {...current};
  incoming.forEach((id, score) {
    final existing = merged[id];
    if (existing == null || score > existing) merged[id] = score;
  });
  return merged;
}
