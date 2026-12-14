/// User-made modifications of the built-in catalog.
///
/// Pure value object describing which built-in questions were edited or
/// deleted and which built-in topic titles/descriptions were changed. It
/// never applies to user-defined topics (their edits persist directly in
/// the stored user topics). JSON encoding and decoding of the persisted
/// shape live in the Data layer.
class CatalogOverrides {
  CatalogOverrides({
    Map<String, (String, String)>? questionEdits,
    Set<String>? deletedQuestionIds,
    Map<String, (String, String)>? topicEdits,
  }) : questionEdits = questionEdits ?? {},
       deletedQuestionIds = deletedQuestionIds ?? {},
       topicEdits = topicEdits ?? {};

  /// Question id -> (prompt, answer) replacements of built-in questions.
  final Map<String, (String, String)> questionEdits;

  /// Ids of built-in questions hidden from the visible catalog.
  final Set<String> deletedQuestionIds;

  /// Topic id -> (title, description) replacements of built-in topics.
  final Map<String, (String, String)> topicEdits;

  bool get isEmpty =>
      questionEdits.isEmpty && deletedQuestionIds.isEmpty && topicEdits.isEmpty;

  /// Deep copy used before mutating the maps, keeping replacements safe to
  /// swap atomically after a successful persist.
  CatalogOverrides copy() => CatalogOverrides(
    questionEdits: {...questionEdits},
    deletedQuestionIds: {...deletedQuestionIds},
    topicEdits: {...topicEdits},
  );
}
