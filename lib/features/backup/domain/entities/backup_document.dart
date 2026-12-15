import '../../../chat_history/domain/entities/chat_archive.dart';

/// Validated, version-independent view of an imported backup.
class BackupDocument {
  BackupDocument({
    required this.catalogPayload,
    required this.topicCount,
    required Map<String, int> scores,
    Map<String, dynamic>? preferences,
    Map<String, String>? ai,
    List<ChatArchiveSnapshot>? chats,
    this.exportedAt,
  }) : scores = Map.unmodifiable(scores),
       preferences = preferences == null ? null : _freezeMap(preferences),
       ai = ai == null ? null : Map.unmodifiable(ai),
       chats = chats == null ? null : List.unmodifiable(chats);

  final String catalogPayload;
  final int topicCount;
  final Map<String, int> scores;
  final Map<String, dynamic>? preferences;
  final Map<String, String>? ai;

  /// Null means history was omitted; an empty list explicitly replaces it.
  final List<ChatArchiveSnapshot>? chats;
  final String? exportedAt;

  int get scoreCount => scores.length;
  int? get chatCount => chats?.length;
}

Map<String, dynamic> _freezeMap(Map<String, dynamic> value) => Map.unmodifiable(
  {for (final entry in value.entries) entry.key: _freezeValue(entry.value)},
);

Object? _freezeValue(Object? value) => switch (value) {
  Map<String, dynamic> map => _freezeMap(map),
  List<dynamic> list => List.unmodifiable(list.map(_freezeValue)),
  Set<dynamic> set => Set.unmodifiable(set.map(_freezeValue)),
  _ => value,
};
