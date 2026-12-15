import '../../../../core/result/result.dart';
import '../entities/backup_document.dart';

/// Coordinates the existing catalog, progress, preferences, and chat stores.
abstract interface class BackupRepository {
  Result<String> exportQuestions();
  Future<Result<void>> importQuestions(String source, {required bool replace});
  Future<Result<String>> createBackup({
    required bool includeChats,
    required DateTime now,
  });
  Result<BackupDocument> parseBackup(String source);
  Future<Result<void>> restoreBackup(
    BackupDocument document, {
    required bool merge,
  });
  Future<Result<void>> resetProgress();
  Future<Result<void>> resetAll();
}
