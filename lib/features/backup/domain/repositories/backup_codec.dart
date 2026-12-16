import '../../../../core/result/result.dart';
import '../entities/backup_document.dart';

/// Encodes and decodes the versioned external backup format.
abstract interface class BackupCodec {
  Result<BackupDocument> decode(String source);
  Result<String> encode(BackupDocument document);
}
