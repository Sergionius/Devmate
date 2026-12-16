import 'package:injectable/injectable.dart';

import '../../domain/repositories/backup_file_transfer.dart';
import '../datasources/transfer_defaults.dart';

/// Implements backup file transfer with the platform file picker and share sheet.
@LazySingleton(as: BackupFileTransfer)
class BackupFileTransferImpl implements BackupFileTransfer {
  const BackupFileTransferImpl();

  @override
  Future<String?> pickJsonFile() => defaultPickJsonFile();

  @override
  Future<void> shareJsonFile(String fileName, String content) =>
      defaultShareJsonFile(fileName, content);
}
