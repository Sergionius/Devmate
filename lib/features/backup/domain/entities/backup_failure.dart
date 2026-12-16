import '../../../../core/errors/app_failure.dart';

/// Stable failures from backup parsing and persistence operations.
final class BackupFailure extends AppFailure {
  const BackupFailure._(super.code, this.isPartialRestore);

  const BackupFailure.invalidDocument()
    : this._(AppFailureCode.validation, false);
  const BackupFailure.operationFailed()
    : this._(AppFailureCode.storageWrite, false);
  const BackupFailure.partialRestore()
    : this._(AppFailureCode.storageWrite, true);

  /// Whether restore mutations may already have changed one or more stores.
  final bool isPartialRestore;
}
