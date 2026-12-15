import 'dart:collection';

/// User-made modifications of the built-in catalog.
///
/// Pure immutable value object describing which built-in questions were
/// edited or deleted and which built-in topic titles/descriptions changed.
/// JSON encoding and decoding of the persisted shape live in the Data layer.
class CatalogOverrides {
  CatalogOverrides({
    Map<String, (String, String)>? questionEdits,
    Set<String>? deletedQuestionIds,
    Map<String, (String, String)>? topicEdits,
  }) : questionEdits = UnmodifiableMapView({...?questionEdits}),
       deletedQuestionIds = UnmodifiableSetView({...?deletedQuestionIds}),
       topicEdits = UnmodifiableMapView({...?topicEdits});

  /// Question id -> (prompt, answer) replacements of built-in questions.
  final Map<String, (String, String)> questionEdits;

  /// Ids of built-in questions hidden from the visible catalog.
  final Set<String> deletedQuestionIds;

  /// Topic id -> (title, description) replacements of built-in topics.
  final Map<String, (String, String)> topicEdits;

  bool get isEmpty =>
      questionEdits.isEmpty && deletedQuestionIds.isEmpty && topicEdits.isEmpty;
}
