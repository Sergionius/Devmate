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
       preferences = preferences == null ? null : Map.unmodifiable(preferences),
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
