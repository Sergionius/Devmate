import '../../../../core/errors/app_failure.dart';
import '../../../../core/result/result.dart';
import '../../../ai_settings/domain/entities/llm_settings.dart';
import '../../../ai_settings/domain/repositories/ai_settings_repository.dart';
import '../../../catalog/domain/entities/catalog_import.dart';
import '../../../catalog/domain/repositories/catalog_codec.dart';
import '../../../catalog/domain/repositories/catalog_transfer.dart';
import '../../../chat_history/domain/repositories/chat_history_access.dart';
import '../../../settings/domain/repositories/preferences_repository.dart';
import '../../../training/domain/repositories/progress_repository.dart';
import '../entities/backup_ai_configuration.dart';
import '../entities/backup_document.dart';
import '../entities/backup_failure.dart';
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
  Result<String> exportQuestions() {
    try {
      return Result.success(
        catalogCodec.encodeSnapshot(catalog.exportSnapshot()),
      );
    } on FormatException {
      return const Result.failure(BackupFailure.invalidDocument());
    } on Exception {
      return const Result.failure(BackupFailure.operationFailed());
    }
  }

  @override
  Future<Result<void>> importQuestions(
    String source, {
    required bool replace,
  }) async {
    var mutationStarted = false;
    try {
      final imported = catalogCodec.decodeImport(source);
      if (!replace) {
        mutationStarted = true;
        final merged = await catalog.mergeImport(imported);
        return merged.isFailure
            ? _restoreFailure(merged, mutationStarted)
            : merged;
      }

      final loaded = await progress.load();
      if (loaded.isFailure) return loaded;
      mutationStarted = true;
      final replaced = await catalog.replaceWithImport(imported);
      if (replaced.isFailure) return _restoreFailure(replaced, mutationStarted);
      final reset = await progress.resetProgress();
      if (reset.isFailure) {
        return const Result.failure(BackupFailure.partialRestore());
      }
      return Result.voidSuccess();
    } on FormatException {
      return const Result.failure(BackupFailure.invalidDocument());
    } on Exception {
      return Result.failure(
        mutationStarted
            ? const BackupFailure.partialRestore()
            : const BackupFailure.operationFailed(),
      );
    }
  }

  @override
  Future<Result<String>> createBackup({
    required bool includeChats,
    required DateTime now,
  }) async {
    try {
      final progressResult = await progress.load();
      if (progressResult case Failure<void>(:final failure)) {
        return Result.failure(failure);
      }
      final aiResult = await aiSettings.load();
      if (aiResult case Failure<LlmSettings>(:final failure)) {
        return Result.failure(failure);
      }
      final ai = (aiResult as Success<LlmSettings>).value;
      final chatsResult = includeChats ? await chatHistory?.export() : null;
      if (chatsResult?.failureOrNull case final failure?) {
        return Result.failure(failure);
      }
      final preferencesResult = await preferences?.exportBackup();
      if (preferencesResult?.failureOrNull case final failure?) {
        return Result.failure(failure);
      }
      return codec.encode(
        BackupDocument(
          catalog: catalog.exportSnapshot(),
          scores: progress.progress.scores,
          exportedAt: now.toUtc().toIso8601String(),
          preferences: preferencesResult?.valueOrNull,
          chats: chatsResult?.valueOrNull,
          ai: BackupAiConfiguration(
            baseUrl: ai.baseUrl.isEmpty ? null : ai.baseUrl,
            model: ai.model.isEmpty ? null : ai.model,
          ),
        ),
      );
    } on Exception {
      return const Result.failure(BackupFailure.operationFailed());
    }
  }

  @override
  Result<BackupDocument> parseBackup(String source) => codec.decode(source);

  @override
  Future<Result<void>> restoreBackup(
    BackupDocument backup, {
    required bool merge,
  }) async {
    var mutationStarted = false;
    try {
      final loaded = await progress.load();
      if (loaded.isFailure) return loaded;

      if (merge) {
        if (backup.topicCount > 0) {
          mutationStarted = true;
          final imported = await catalog.mergeImport(
            CatalogImport.fromSnapshot(backup.catalog),
          );
          if (imported.isFailure) {
            return _restoreFailure(imported, mutationStarted);
          }
        }
        mutationStarted = true;
        final restoredProgress = await progress.restoreProgress(
          backup.scores,
          merge: true,
        );
        if (restoredProgress.isFailure) {
          return _restoreFailure(restoredProgress, mutationStarted);
        }
        final backupChats = backup.chats;
        final history = chatHistory;
        if (backupChats != null && history != null) {
          final chats = await history.import(backupChats, merge: true);
          if (chats.isFailure) {
            return _restoreFailure(chats, mutationStarted);
          }
        }
        return Result.voidSuccess();
      }

      mutationStarted = true;
      final catalogResult = await catalog.restoreSnapshot(backup.catalog);
      if (catalogResult.isFailure) {
        return _restoreFailure(catalogResult, mutationStarted);
      }
      final progressResult = await progress.restoreProgress(backup.scores);
      if (progressResult.isFailure) {
        return _restoreFailure(progressResult, mutationStarted);
      }
      final preferenceRepository = preferences;
      if (preferenceRepository != null) {
        final preferencesResult = await preferenceRepository.restoreBackup(
          backup.preferences,
        );
        if (preferencesResult.isFailure) {
          return _restoreFailure(preferencesResult, mutationStarted);
        }
      }
      final backupChats = backup.chats;
      final history = chatHistory;
      if (backupChats != null && history != null) {
        final chats = await history.import(backupChats, merge: false);
        if (chats.isFailure) {
          return _restoreFailure(chats, mutationStarted);
        }
      }
      final ai = backup.ai;
      if (ai != null && !ai.isEmpty) {
        final currentResult = await aiSettings.load();
        late final LlmSettings current;
        switch (currentResult) {
          case Success<LlmSettings>(:final value):
            current = value;
          case Failure<LlmSettings>(:final failure):
            return _partial(failure, mutationStarted);
        }
        final saveResult = await aiSettings.save(
          current.copyWith(
            baseUrl: ai.baseUrl ?? current.baseUrl,
            model: ai.model ?? current.model,
          ),
        );
        if (saveResult.isFailure) return _restoreFailure(saveResult, true);
      }
      return Result.voidSuccess();
    } on Exception {
      return Result.failure(
        mutationStarted
            ? const BackupFailure.partialRestore()
            : const BackupFailure.operationFailed(),
      );
    }
  }

  Result<void> _restoreFailure<T>(Result<T> result, bool mutationStarted) =>
      switch (result) {
        Failure<T>(:final failure) => _partial(failure, mutationStarted),
        Success<T>() => throw StateError('Expected a failed restore result'),
      };

  Result<void> _partial(AppFailure failure, bool mutationStarted) =>
      mutationStarted && failure.code == AppFailureCode.storageWrite
      ? const Result.failure(BackupFailure.partialRestore())
      : Result.failure(failure);

  @override
  Future<Result<void>> resetProgress() async {
    try {
      final loaded = await progress.load();
      if (loaded.isFailure) return loaded;
      return await progress.resetProgress();
    } on Exception {
      return const Result.failure(BackupFailure.operationFailed());
    }
  }

  @override
  Future<Result<void>> resetAll() async {
    var mutated = false;
    try {
      final loaded = await progress.load();
      if (loaded.isFailure) return loaded;
      mutated = true;
      final catalogResult = await catalog.resetCatalog();
      if (catalogResult.isFailure) {
        return _restoreFailure(catalogResult, mutated);
      }
      final progressResult = await progress.resetProgress();
      if (progressResult.isFailure) {
        return _restoreFailure(progressResult, mutated);
      }
      final clearResult = await aiSettings.clear();
      if (clearResult.isFailure) return _restoreFailure(clearResult, mutated);
      return Result.voidSuccess();
    } on Exception {
      return Result.failure(
        mutated
            ? const BackupFailure.partialRestore()
            : const BackupFailure.operationFailed(),
      );
    }
  }
}
