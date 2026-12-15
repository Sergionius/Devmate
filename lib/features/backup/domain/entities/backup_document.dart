import '../../../catalog/domain/entities/catalog_snapshot.dart';
import '../../../chat_history/domain/entities/chat_archive.dart';
import '../../../settings/domain/entities/app_preferences.dart';

/// Validated, version-independent view of an imported backup.
class BackupDocument {
  BackupDocument({
    required this.catalog,
    required Map<String, int> scores,
    this.preferences,
    Map<String, String>? ai,
    List<ChatArchiveSnapshot>? chats,
    this.exportedAt,
  }) : scores = Map.unmodifiable(scores),
       ai = ai == null ? null : Map.unmodifiable(ai),
       chats = chats == null ? null : List.unmodifiable(chats);

  /// User-owned catalog content, independent of the backup JSON envelope.
  final CatalogSnapshot catalog;
  final Map<String, int> scores;

  /// Null means the backup omitted preferences entirely.
  final AppPreferencesBackup? preferences;
  final Map<String, String>? ai;

  /// Null means history was omitted; an empty list explicitly replaces it.
  final List<ChatArchiveSnapshot>? chats;
  final String? exportedAt;

  int get topicCount => catalog.topics.length;
  int get scoreCount => scores.length;
  int? get chatCount => chats?.length;
}
