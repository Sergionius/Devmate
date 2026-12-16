/// Provides platform file access for importing and exporting backup data.
abstract interface class BackupFileTransfer {
  /// Reads a selected JSON file, or returns `null` when the picker is canceled.
  Future<String?> pickJsonFile();

  /// Shares or saves a JSON document with the supplied [fileName].
  Future<void> shareJsonFile(String fileName, String content);
}
