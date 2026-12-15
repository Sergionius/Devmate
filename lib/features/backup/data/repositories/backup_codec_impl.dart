import 'dart:convert';

import 'package:injectable/injectable.dart';

import '../../../../core/result/result.dart';
import '../../../catalog/domain/repositories/catalog_codec.dart';
import '../../../chat_history/domain/entities/chat_archive.dart';
import '../../../chat_history/domain/entities/chat_summary.dart';
import '../../../settings/domain/entities/app_preferences.dart';
import '../../domain/entities/backup_ai_configuration.dart';
import '../../domain/entities/backup_document.dart';
import '../../domain/entities/backup_failure.dart';
import '../../domain/repositories/backup_codec.dart';
import '../datasources/data_transfer.dart';

/// The existing version-1 JSON envelope, mapped to immutable domain snapshots.
@LazySingleton(as: BackupCodec)
class BackupCodecImpl implements BackupCodec {
  const BackupCodecImpl({required this.catalogCodec});

  final CatalogCodec catalogCodec;

  @override
  Result<BackupDocument> decode(String source) {
    try {
      final backup = DevmateBackup.parse(source);
      final catalog = catalogCodec.decodeSnapshot(jsonEncode(backup.catalog));
      return Result.success(
        BackupDocument(
          catalog: catalog,
          scores: backup.scores,
          preferences: _preferencesFromJson(backup.preferences),
          ai: _aiFromJson(backup.ai),
          chats: backup.chats?.map(_toSnapshot).toList(),
          exportedAt: backup.exportedAt,
        ),
      );
    } on FormatException {
      return const Result.failure(BackupFailure.invalidDocument());
    }
  }

  @override
  Result<String> encode(BackupDocument document) {
    try {
      return Result.success(
        DevmateBackup(
          catalog: jsonDecode(
            catalogCodec.encodeSnapshot(document.catalog),
          ) as Map<String, dynamic>,
          scores: document.scores,
          preferences: _preferencesToJson(document.preferences),
          ai: _aiToJson(document.ai),
          chats: document.chats?.map(_toBackup).toList(),
          exportedAt: document.exportedAt,
        ).encode(),
      );
    } on FormatException {
      return const Result.failure(BackupFailure.invalidDocument());
    }
  }

  BackupAiConfiguration? _aiFromJson(Map<String, String>? json) {
    if (json == null) return null;
    final result = BackupAiConfiguration(
      baseUrl: json['baseUrl'],
      model: json['model'],
    );
    return result.isEmpty ? null : result;
  }

  Map<String, String>? _aiToJson(BackupAiConfiguration? settings) {
    if (settings == null || settings.isEmpty) return null;
    return {'baseUrl': ?settings.baseUrl, 'model': ?settings.model};
  }

  AppPreferencesBackup? _preferencesFromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    AppLanguage? language;
    if (json['language'] case final String code) {
      language = switch (code) {
        'ru' => AppLanguage.russian,
        'en' => AppLanguage.english,
        'system' => AppLanguage.system,
        _ => null,
      };
    }
    AppThemePreference? theme;
    if (json['theme'] case final String code) {
      theme = switch (code) {
        'dark' => AppThemePreference.dark,
        'light' => AppThemePreference.light,
        'system' => AppThemePreference.system,
        _ => null,
      };
    }
    final aiDisabled = json['aiDisabled'];
    return AppPreferencesBackup(
      language: language,
      theme: theme,
      aiDisabled: aiDisabled is bool ? aiDisabled : null,
    );
  }

  Map<String, dynamic>? _preferencesToJson(AppPreferencesBackup? preferences) {
    if (preferences == null) return null;
    return {
      if (preferences.theme case final theme?)
        'theme': switch (theme) {
          AppThemePreference.dark => 'dark',
          AppThemePreference.light => 'light',
          AppThemePreference.system => 'system',
        },
      if (preferences.language case AppLanguage.system) 'language': 'system',
      if (preferences.language case AppLanguage.russian) 'language': 'ru',
      if (preferences.language case AppLanguage.english) 'language': 'en',
      ...?_optionalAiDisabled(preferences.aiDisabled),
    };
  }

  Map<String, bool>? _optionalAiDisabled(bool? value) =>
      value == null ? null : {'aiDisabled': value};

  BackupChatArchive _toBackup(ChatArchiveSnapshot archive) => BackupChatArchive(
    id: archive.chat.id,
    title: archive.chat.title,
    updatedAt: archive.chat.updatedAt,
    messages: archive.messages,
  );

  ChatArchiveSnapshot _toSnapshot(BackupChatArchive archive) =>
      ChatArchiveSnapshot(
        chat: ChatSummary(
          id: archive.id,
          title: archive.title,
          updatedAt: archive.updatedAt,
        ),
        messages: archive.messages,
      );
}
