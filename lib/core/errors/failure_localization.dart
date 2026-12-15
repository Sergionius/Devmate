import '../../l10n/app_localizations.dart';
import 'app_failure.dart';

/// Maps sanitized failure categories to user-facing localized messages.
extension FailureLocalization on AppLocalizations {
  String failureMessage(AppFailure failure) => switch (failure.code) {
    AppFailureCode.storageRead => failureStorageRead,
    AppFailureCode.storageWrite => failureStorageWrite,
    AppFailureCode.storageUnavailable => failureStorageUnavailable,
    AppFailureCode.validation => failureInvalidInput,
    AppFailureCode.networkRequestFailed => failureNetworkRequest,
    AppFailureCode.networkTimeout => failureNetworkTimeout,
    AppFailureCode.networkBadResponse => failureNetworkResponse,
    AppFailureCode.networkUnavailable => failureNetworkUnavailable,
    AppFailureCode.configurationMissing => failureConfigurationMissing,
    AppFailureCode.configurationInvalid => failureConfigurationInvalid,
    AppFailureCode.cancelled => failureCancelled,
  };
}
