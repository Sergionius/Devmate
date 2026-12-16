/// Stable, non-localized identifiers for the failure categories shared by
/// all features.
///
/// Feature modules may specialize a category with their own failure class
/// (see the documentation on [AppFailure]); the codes remain the shared
/// vocabulary used when switching on a failure.
enum AppFailureCode {
  /// Reading persisted data failed (missing, corrupted, or locked storage).
  storageRead,

  /// Writing persisted data failed.
  storageWrite,

  /// The storage backend itself is unavailable (platform channel, database).
  storageUnavailable,

  /// Input data or a document did not satisfy the domain rules.
  validation,

  /// The remote endpoint could not be reached.
  networkRequestFailed,

  /// The request did not complete within the allowed time.
  networkTimeout,

  /// The endpoint answered, but the payload was unusable.
  networkBadResponse,

  /// No usable network connection is available.
  networkUnavailable,

  /// A required configuration value is missing (e.g. no API key configured).
  configurationMissing,

  /// A configuration value is present but unusable.
  configurationInvalid,

  /// The operation was cancelled by the user or the system.
  cancelled,
}

/// Base class for every typed application failure.
///
/// Failures carry only sanitized, developer-facing metadata. They never
/// contain:
///
/// - localized strings (localization is the responsibility of Presentation),
/// - API keys, tokens, or other secrets,
/// - raw provider diagnostics, HTTP payloads, or exception messages that may
///   embed such data.
///
/// The five shared categories ([StorageFailure], [ValidationFailure],
/// [NetworkFailure], [ConfigurationFailure], and [CancellationFailure])
/// cover the common cases. Feature modules may specialize a category by
/// extending it, for example:
///
/// ```dart
/// final class ChatNetworkFailure extends NetworkFailure {
///   const ChatNetworkFailure({String? message})
///       : super(AppFailureCode.networkBadResponse, message: message);
/// }
/// ```
///
/// All fields are non-localized and sanitized so failures remain safe to
/// log; user-facing explanations are produced by Presentation from the
/// failure type and code.
base class AppFailure {
  const AppFailure(this.code, {this.message});

  /// The shared failure category identifier.
  final AppFailureCode code;

  /// Optional short, non-localized, sanitized context for logs.
  ///
  /// Must not contain localized text, credentials, or raw provider output.
  final String? message;

  @override
  String toString() => message == null
      ? '$runtimeType(${code.name})'
      : '$runtimeType(${code.name}, $message)';
}

/// A failure of local persistence: reading, writing, or reaching storage.
base class StorageFailure extends AppFailure {
  const StorageFailure(super.code, {super.message});

  const StorageFailure.read({String? message})
    : this(AppFailureCode.storageRead, message: message);

  const StorageFailure.write({String? message})
    : this(AppFailureCode.storageWrite, message: message);

  const StorageFailure.unavailable({String? message})
    : this(AppFailureCode.storageUnavailable, message: message);
}

/// A failure of domain validation: malformed or inapplicable input.
base class ValidationFailure extends AppFailure {
  const ValidationFailure(super.code, {super.message});

  const ValidationFailure.malformed({String? message})
    : this(AppFailureCode.validation, message: message);
}

/// A failure of a remote call: unreachable, timed out, or unusable response.
base class NetworkFailure extends AppFailure {
  const NetworkFailure(super.code, {super.message});

  const NetworkFailure.requestFailed({String? message})
    : this(AppFailureCode.networkRequestFailed, message: message);

  const NetworkFailure.timeout({String? message})
    : this(AppFailureCode.networkTimeout, message: message);

  const NetworkFailure.badResponse({String? message})
    : this(AppFailureCode.networkBadResponse, message: message);

  const NetworkFailure.unavailable({String? message})
    : this(AppFailureCode.networkUnavailable, message: message);
}

/// A failure of configuration: a required value is missing or unusable.
base class ConfigurationFailure extends AppFailure {
  const ConfigurationFailure(super.code, {super.message});

  const ConfigurationFailure.missing({String? message})
    : this(AppFailureCode.configurationMissing, message: message);

  const ConfigurationFailure.invalid({String? message})
    : this(AppFailureCode.configurationInvalid, message: message);
}

/// The operation was cancelled by the user or the system.
///
/// Cancellation is an expected outcome, not an error: callers use it to stop
/// work quietly without surfacing an error to the user.
base class CancellationFailure extends AppFailure {
  const CancellationFailure({super.message}) : super(AppFailureCode.cancelled);
}
