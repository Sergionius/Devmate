import 'dart:convert';

import 'package:injectable/injectable.dart';

import '../../../chat_history/data/mappers/chat_message_mapper.dart';
import '../../../chat_history/data/repositories/chat_history_repository.dart';
import '../../../chat_history/domain/entities/chat_archive.dart';
import '../../../chat_history/domain/entities/chat_summary.dart';
import '../../domain/entities/backup_document.dart';
import '../../domain/repositories/backup_codec.dart';
import '../datasources/data_transfer.dart';

/// The existing version-1 JSON envelope, mapped to immutable domain snapshots.
@LazySingleton(as: BackupCodec)
class BackupCodecImpl implements BackupCodec {
  const BackupCodecImpl();

  @override
  BackupDocument decode(String source) {
    final backup = DevmateBackup.parse(source);
    final topics = backup.catalog['topics'];
    return BackupDocument(
      catalogPayload: jsonEncode(backup.catalog),
      topicCount: topics is List ? topics.length : 0,
      scores: backup.scores,
      preferences: backup.preferences,
      ai: backup.ai,
      chats: backup.chats?.map(_toSnapshot).toList(),
      exportedAt: backup.exportedAt,
    );
  }

  @override
  String encode(BackupDocument document) => DevmateBackup(
    catalog: jsonDecode(document.catalogPayload) as Map<String, dynamic>,
    scores: document.scores,
    preferences: document.preferences,
    ai: document.ai,
    chats: document.chats?.map(_toLegacy).toList(),
    exportedAt: document.exportedAt,
  ).encode();

  ChatArchive _toLegacy(ChatArchiveSnapshot archive) => ChatArchive(
    SavedChat(
      id: archive.chat.id,
      title: archive.chat.title,
      updatedAt: archive.chat.updatedAt,
    ),
    archive.messages.map(toLegacyMessage).toList(),
  );

  ChatArchiveSnapshot _toSnapshot(ChatArchive archive) => ChatArchiveSnapshot(
    chat: ChatSummary(
      id: archive.chat.id,
      title: archive.chat.title,
      updatedAt: archive.chat.updatedAt,
    ),
    messages: archive.messages.map(toChatMessage),
  );
}
