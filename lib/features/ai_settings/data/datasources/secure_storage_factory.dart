import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Creates the app's secure-storage client with the platform configuration
/// required for local API-key persistence.
FlutterSecureStorage createSecureStorage() => const FlutterSecureStorage(
  mOptions: MacOsOptions(usesDataProtectionKeychain: false),
);
