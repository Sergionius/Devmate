import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/entities/catalog_import.dart';
import '../../../catalog/domain/repositories/catalog_codec.dart';
import '../../../catalog/domain/repositories/catalog_transfer.dart';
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
    required this.catalogCodec,
    required this.progress,
    required this.aiSettings,
    this.preferences,
    this.chatHistory,
  });

  final BackupCodec codec;
  final CatalogTransfer catalog;
  final CatalogCodec catalogCodec;
  final ProgressRepository progress;
  final AiSettingsRepository aiSettings;
  final PreferencesRepository? preferences;
  final ChatHistoryAccess? chatHistory;

  @override
  String exportQuestions() =>
      catalogCodec.encodeSnapshot(catalog.exportSnapshot());

  @override
  Future<void> importQuestions(String source, {required bool replace}) async {
    if (replace) {
      await _requireProgress(progress.load());
      await _requireCatalogSuccess(
        catalog.replaceWithImport(catalogCodec.decodeImport(source)),
      );
      await progress.resetProgress();
    } else {
      await _requireCatalogSuccess(
        catalog.mergeImport(catalogCodec.decodeImport(source)),
      );
    }
  }

  @override
  Future<String> createBackup({
    required bool includeChats,
    required DateTime now,
  }) async {
    await _requireProgress(progress.load());
    final aiResult = await aiSettings.load();
    if (aiResult case Failure<LlmSettings>(:final failure)) throw failure;
    final ai = (aiResult as Success<LlmSettings>).value;
    final chatsResult = includeChats ? await chatHistory?.export() : null;
    if (chatsResult?.failureOrNull case final failure?) throw failure;
    final chats = chatsResult?.valueOrNull;
    final preferencesResult = await preferences?.exportBackup();
    if (preferencesResult?.failureOrNull case final failure?) {
      throw failure;
    }
    return codec.encode(
      BackupDocument(
        catalog: catalog.exportSnapshot(),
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
    return backup;
  }

  @override
  Future<void> restoreBackup(
    BackupDocument backup, {
    required bool merge,
  }) async {
    try {
      await _requireProgress(progress.load());
      if (merge) {
        if (backup.topicCount > 0) {
          await _requireCatalogSuccess(
            catalog.mergeImport(CatalogImport.fromSnapshot(backup.catalog)),
          );
        }
        await _requireProgress(
          progress.restoreProgress(backup.scores, merge: true),
        );
        if (backup.chats != null) {
          await _requireHistory(
            chatHistory?.import(backup.chats!, merge: true),
          );
        }
        return;
      }
      await _requireCatalogSuccess(catalog.restoreSnapshot(backup.catalog));
      await _requireProgress(progress.restoreProgress(backup.scores));
      final preferencesResult = await preferences?.restoreBackup(
        backup.preferences,
      );
      if (preferencesResult?.isFailure ?? false) {
        throw preferencesResult!.failureOrNull!;
      }
      if (backup.chats != null) {
        await _requireHistory(chatHistory?.import(backup.chats!, merge: false));
      }
      final ai = backup.ai;
      if (ai != null &&
          (ai.containsKey('baseUrl') || ai.containsKey('model'))) {
        final currentResult = await aiSettings.load();
        if (currentResult case Failure<LlmSettings>(:final failure)) {
          throw failure;
        }
        final current = (currentResult as Success<LlmSettings>).value;
        final saveResult = await aiSettings.save(
          current.copyWith(
            baseUrl: ai['baseUrl'] ?? current.baseUrl,
            model: ai['model'] ?? current.model,
          ),
        );
        if (saveResult case Failure<void>(:final failure)) throw failure;
      }
    } catch (_) {
      throw const BackupRestoreException();
    }
  }

  Future<void> _requireCatalogSuccess(Future<Result<void>> operation) async {
    final result = await operation;
    if (result case Failure<void>(:final failure)) throw failure;
  }

  Future<void> _requireHistory(Future<Result<void>>? operation) async {
    if (operation == null) return;
    final result = await operation;
    if (result case Failure<void>(:final failure)) throw failure;
  }

  Future<void> _requireProgress(Future<Result<void>> operation) async {
    final result = await operation;
    if (result case Failure<void>(:final failure)) throw failure;
  }

  @override
  Future<void> resetProgress() async {
    await _requireProgress(progress.load());
    await _requireProgress(progress.resetProgress());
  }

  @override
  Future<void> resetAll() async {
    await progress.load();
    await _requireCatalogSuccess(catalog.resetCatalog());
    await _requireProgress(progress.resetProgress());
    final clearResult = await aiSettings.clear();
    if (clearResult case Failure<void>(:final failure)) throw failure;
  }
}
