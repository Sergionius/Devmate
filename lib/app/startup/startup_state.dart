import 'package:go_router/go_router.dart';

/// Application startup lifecycle owned by the startup cubit.
///
/// The states gate the whole application: no normal route exists until the
/// first catalog load succeeded, and a failed load is recoverable only
/// through the explicit retry action on the startup error screen.
sealed class StartupState {
  const StartupState();
}

/// Catalog initialization (first attempt or explicit retry) is running.
///
/// The first attempt completes before the first rendered frame; a retry
/// briefly shows a minimal loading screen. No application route exists in
/// this state.
class StartupInitializing extends StartupState {
  const StartupInitializing();
}

/// The initial catalog load failed.
///
/// The blocking startup error screen is shown: persisted data is untouched,
/// progress was not initialized, and no application route exists, so
/// navigation cannot bypass the failure state.
class StartupFailed extends StartupState {
  const StartupFailed();
}

/// Startup succeeded.
///
/// The single application router has been created and attached exactly once;
/// normal routes are now reachable, including any originally requested deep
/// link.
class StartupReady extends StartupState {
  const StartupReady(this.router);

  final GoRouter router;
}
