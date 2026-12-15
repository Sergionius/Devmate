import '../../../chat_history/domain/entities/chat_archive.dart';
import '../../../settings/domain/entities/app_preferences.dart';

/// Validated, version-independent view of an imported backup.
class BackupDocument {
  BackupDocument({
    required this.catalogPayload,
    required this.topicCount,
    required Map<String, int> scores,
    this.preferences,
    Map<String, String>? ai,
    List<ChatArchiveSnapshot>? chats,
    this.exportedAt,
  }) : scores = Map.unmodifiable(scores),
       ai = ai == null ? null : Map.unmodifiable(ai),
       chats = chats == null ? null : List.unmodifiable(chats);

  final String catalogPayload;
  final int topicCount;
  final Map<String, int> scores;

  /// Null means the backup omitted preferences entirely.
  final AppPreferencesBackup? preferences;
  final Map<String, String>? ai;

  /// Null means history was omitted; an empty list explicitly replaces it.
  final List<ChatArchiveSnapshot>? chats;
  final String? exportedAt;

  int get scoreCount => scores.length;
  int? get chatCount => chats?.length;
}
