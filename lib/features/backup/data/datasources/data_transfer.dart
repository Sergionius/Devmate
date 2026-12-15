import 'dart:convert';

import '../../../ai_settings/domain/entities/llm_error_kind.dart';
import '../../../chat_history/domain/entities/chat_message.dart';

export '../../domain/entities/backup_filename.dart';

class BackupChatArchive {
  const BackupChatArchive({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.messages,
  });

  final String id;
  final String title;
  final DateTime updatedAt;
  final List<ChatMessage> messages;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'messages': [
      for (final message in messages)
        {
          'role': message.role.name,
          'text': message.text,
          if (message.failed) 'failed': true,
          if (message.errorKind != null) 'errorKind': message.errorKind!.name,
        },
    ],
  };

  static BackupChatArchive parse(Object? raw) {
    if (raw is! Map ||
        raw['id'] is! String ||
        (raw['id'] as String).isEmpty ||
        raw['title'] is! String ||
        raw['updatedAt'] is! String ||
        DateTime.tryParse(raw['updatedAt'] as String) == null ||
        raw['messages'] is! List) {
      throw const FormatException('Invalid chat');
    }
    final parsed = <ChatMessage>[];
    for (final item in raw['messages'] as List) {
      if (item is! Map ||
          item['text'] is! String ||
          (item['role'] != 'user' && item['role'] != 'assistant') ||
          (item['failed'] != null && item['failed'] is! bool) ||
          (item['errorKind'] != null && item['errorKind'] is! String)) {
        throw const FormatException('Invalid chat message');
      }
      final kind = item['errorKind'];
      parsed.add(
        ChatMessage(
          role: item['role'] == 'user'
              ? ChatMessageRole.user
              : ChatMessageRole.assistant,
          text: item['text'] as String,
          failed: item['failed'] == true,
          errorKind: kind == null
              ? null
              : LlmErrorKind.values
                    .where((value) => value.name == kind)
                    .firstOrNull,
        ),
      );
    }
    return BackupChatArchive(
      id: raw['id'] as String,
      title: raw['title'] as String,
      updatedAt: DateTime.parse(raw['updatedAt'] as String),
      messages: List.unmodifiable(parsed),
    );
  }
}

/// Envelope format for a full Devmate backup file: the user topic catalog,
/// training progress, preferences, and optionally general chat history.
/// API keys are never included — they
/// stay in the platform secret store of each device.
///
/// Envelope layout (version 1):
/// ```json
/// {
///   "format": "devmate-backup",
///   "version": 1,
///   "exportedAt": "2026-02-14T10:30:00.000Z",
///   "catalog": {"version": 1, "topics": [...]},
///   "progress": {"scores": {"<questionId>": 5|10}},
///   "preferences": {"theme": "dark", "language": "ru", "aiDisabled": false},
///   "ai": {"baseUrl": "…", "model": "…"},
///   "chats": [{"id": "…", "title": "…", "updatedAt": "…", "messages": […]}]
/// }
/// ```
class DevmateBackup {
  DevmateBackup({
    required this.catalog,
    required this.scores,
    this.exportedAt,
    Map<String, dynamic>? preferences,
    Map<String, String>? ai,
    this.chats,
  }) : preferences = preferences == null ? null : Map.unmodifiable(preferences),
       ai = _nonEmpty(ai);

  static const formatId = 'devmate-backup';
  static const supportedVersion = 1;

  /// Raw `{"version": 1, "topics": [...]}` catalog document. The catalog
  /// codec validates its internal schema during backup decoding.
  final Map<String, dynamic> catalog;

  /// Training progress: question ID → self-assessment score (5 or 10).
  final Map<String, int> scores;

  /// ISO-8601 timestamp of when the backup was created, if provided.
  final String? exportedAt;
  final Map<String, dynamic>? preferences;
  final Map<String, String>? ai;

  /// Null means the export excluded history; an empty list explicitly replaces it.
  final List<BackupChatArchive>? chats;

  static T? _nonEmpty<T extends Map>(T? map) =>
      map == null || map.isEmpty ? null : map;

  String encode() => const JsonEncoder.withIndent('  ').convert({
    'format': formatId,
    'version': supportedVersion,
    if (exportedAt != null) 'exportedAt': exportedAt,
    'catalog': catalog,
    'progress': {'scores': scores},
    if (preferences != null) 'preferences': preferences,
    if (ai != null) 'ai': ai,
    if (chats != null) 'chats': [for (final chat in chats!) chat.toJson()],
  });

  /// Strict about the envelope identity and shape, tolerant about entry
  /// values: malformed progress entries are dropped, unknown keys ignored.
  /// The catalog payload itself is validated later by the catalog layer.
  static DevmateBackup parse(String source) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const FormatException('Invalid JSON');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object');
    }
    if (decoded['format'] != formatId) {
      throw const FormatException('missing "format": "devmate-backup" marker');
    }
    final version = decoded['version'];
    if (version is! int || version < 1 || version > supportedVersion) {
      throw const FormatException('Unsupported backup version');
    }
    final catalog = decoded['catalog'];
    if (catalog is! Map<String, dynamic>) {
      throw const FormatException('Missing catalog data');
    }
    return DevmateBackup(
      catalog: catalog,
      scores: _parseScores(decoded['progress']),
      exportedAt: decoded['exportedAt'] is String
          ? decoded['exportedAt'] as String
          : null,
      preferences: _typedMap(decoded['preferences']),
      ai: _stringMap(decoded['ai']),
      chats: decoded.containsKey('chats')
          ? _parseChats(decoded['chats'])
          : null,
    );
  }

  static List<BackupChatArchive> _parseChats(Object? raw) {
    if (raw is! List) throw const FormatException('Invalid chat history');
    final chats = [for (final item in raw) BackupChatArchive.parse(item)];
    if (chats.map((chat) => chat.id).toSet().length != chats.length) {
      throw const FormatException('Duplicate chat IDs');
    }
    return chats;
  }

  static Map<String, dynamic>? _typedMap(dynamic raw) =>
      raw is Map<String, dynamic> ? raw : null;

  static Map<String, String> _stringMap(dynamic raw) {
    final map = _typedMap(raw);
    if (map == null) return {};
    return {
      for (final entry in map.entries)
        if (entry.value is String) entry.key: entry.value as String,
    };
  }

  static Map<String, int> _parseScores(dynamic raw) {
    final scores = raw is Map<String, dynamic> ? raw['scores'] : null;
    if (scores is! Map) return {};
    return {
      for (final entry in scores.entries)
        if (entry.key is String && (entry.value == 5 || entry.value == 10))
          entry.key as String: entry.value as int,
    };
  }
}
