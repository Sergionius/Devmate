import 'package:get_it/get_it.dart';

/// Registers dependencies that injectable cannot generate:
///
/// - platform-channel backed services and conditional IO/web implementations,
/// - third-party clients that require manual construction or configuration,
/// - instances owned by the host platform (e.g. the Telegram bridge).
///
/// Called by `configureDependencies` before the generated initializer runs,
/// so generated factories can depend on anything registered here. The
/// [environment] parameter mirrors the injectable environment and allows
/// environment-specific overrides, which keeps test configurations isolated
/// from production registrations.
///
/// Intentionally empty for now: the concrete application dependencies are
/// wired here in the following migration tasks.
void registerExternalDependencies(GetIt getIt, {String? environment}) {
  // Nothing external to register yet.
}
