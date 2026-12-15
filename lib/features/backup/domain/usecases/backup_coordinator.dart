import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/repositories/catalog_repository.dart';
import '../../../chat_history/domain/repositories/chat_history_access.dart';
import '../../../settings/domain/repositories/preferences_repository.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../entities/backup_document.dart';
import '../repositories/backup_codec.dart';
import '../repositories/backup_repository.dart';

/// Coordinates existing stores without changing their write order or schemas.
class BackupCoordinator implements BackupRepository {
  const BackupCoordinator({
    required this.codec,
    required this.catalog,
    required this.progress,
    required this.aiSettings,
    this.preferences,
    this.chatHistory,
  });

  final BackupCodec codec;
  final CatalogRepository catalog;
  final ProgressRepository progress;
  final AiSettingsRepository aiSettings;
  final PreferencesRepository? preferences;
  final ChatHistoryAccess? chatHistory;

  @override
  String exportQuestions() => catalog.exportJson();

  @override
  Future<void> importQuestions(String source, {required bool replace}) async {
    if (replace) {
      await progress.load();
      await catalog.importJson(source);
      await progress.resetProgress();
    } else {
      await catalog.addJson(source);
    }
  }

  @override
  Future<String> createBackup({
    required bool includeChats,
    required DateTime now,
  }) async {
    await progress.load();
    final ai = await aiSettings.load();
    final chats = includeChats ? await chatHistory?.export() : null;
    final preferencesResult = await preferences?.exportBackup();
    if (preferencesResult?.failureOrNull case final failure?) {
      throw failure;
    }
    return codec.encode(
      BackupDocument(
        catalogPayload: catalog.exportJson(),
        topicCount: 0,
        scores: progress.progress.scores,
        exportedAt: now.toUtc().toIso8601String(),
        preferences: preferencesResult?.valueOrNull,
        chats: chats,
        ai: {
          if (ai.baseUrl.isNotEmpty) 'baseUrl': ai.baseUrl,
          if (ai.model.isNotEmpty) 'model': ai.model,
        },
      ),
    );
  }

  @override
  BackupDocument parseBackup(String source) {
    final backup = codec.decode(source);
    catalog.validateRestoreJson(backup.catalogPayload);
    return backup;
  }

  @override
  Future<void> restoreBackup(
    BackupDocument backup, {
    required bool merge,
  }) async {
    try {
      await progress.load();
      if (merge) {
        if (backup.topicCount > 0) await catalog.addJson(backup.catalogPayload);
        await progress.restoreProgress(backup.scores, merge: true);
        if (backup.chats != null) {
          await chatHistory?.import(backup.chats!, merge: true);
        }
        return;
      }
      await catalog.restoreJson(backup.catalogPayload);
      await progress.restoreProgress(backup.scores);
      final preferencesResult = await preferences?.restoreBackup(
        backup.preferences,
      );
      if (preferencesResult?.isFailure ?? false) {
        throw preferencesResult!.failureOrNull!;
      }
      if (backup.chats != null) {
        await chatHistory?.import(backup.chats!, merge: false);
      }
      final ai = backup.ai;
      if (ai != null &&
          (ai.containsKey('baseUrl') || ai.containsKey('model'))) {
        final current = await aiSettings.load();
        await aiSettings.save(
          current.copyWith(
            baseUrl: ai['baseUrl'] ?? current.baseUrl,
            model: ai['model'] ?? current.model,
          ),
        );
      }
    } catch (_) {
      throw const BackupRestoreException();
    }
  }

  @override
  Future<void> resetProgress() async {
    await progress.load();
    await progress.resetProgress();
  }

  @override
  Future<void> resetAll() async {
    await progress.load();
    await catalog.reset();
    await progress.resetProgress();
    await aiSettings.clear();
  }
}
