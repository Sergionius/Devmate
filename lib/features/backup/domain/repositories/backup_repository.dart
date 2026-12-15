import '../entities/backup_document.dart';

/// A restore failed after mutations began; some stores may already be changed.
class BackupRestoreException implements Exception {
  const BackupRestoreException();
}

/// Coordinates the existing catalog, progress, preferences, and chat stores.
abstract interface class BackupRepository {
  String exportQuestions();
  Future<void> importQuestions(String source, {required bool replace});
  Future<String> createBackup({
    required bool includeChats,
    required DateTime now,
  });
  BackupDocument parseBackup(String source);
  Future<void> restoreBackup(BackupDocument document, {required bool merge});
  Future<void> resetProgress();
  Future<void> resetAll();
}
