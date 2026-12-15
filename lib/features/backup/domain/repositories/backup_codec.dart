import '../entities/backup_document.dart';

/// Encodes and decodes the versioned external backup format.
abstract interface class BackupCodec {
  BackupDocument decode(String source);
  String encode(BackupDocument document);
}
