import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/app_environment.dart';
import '../../features/catalog/domain/repositories/catalog_reader.dart';
import '../../features/training/domain/repositories/progress_repository.dart';
import 'startup_state.dart';

/// Coordinates application startup.
///
/// Created exactly once by application composition (bootstrap) as the single
/// owner of the startup sequence: it observes the typed result of the first
/// catalog load attempt, starts progress initialization only after the
/// catalog snapshot is authoritative, and creates and attaches the single
/// application router after readiness.
///
/// The same instance serves the initial attempt and every explicit retry
/// from the startup error screen. Retries reuse the repository instances
/// captured at construction — dependency configuration is never repeated.
/// Overlapping requests are suppressed and a completed startup never
/// re-initializes.
class StartupCubit extends Cubit<StartupState> {
  StartupCubit({
    required this._catalog,
    required this._progress,
    required this._environment,
    required this._createRouter,
  }) : super(const StartupInitializing());

  final CatalogReader _catalog;
  final ProgressReader _progress;
  final AppEnvironment _environment;
  final GoRouter Function() _createRouter;

  GoRouter? _router;
  bool _initializing = false;

  /// Runs the initial catalog load or an explicit retry after a failure.
  ///
  /// On success the single application router is created exactly once and
  /// attached to the environment; the originally requested route or deep
  /// link is resolved by that router from the platform initial location,
  /// which is preserved while startup was blocked. On failure the cubit
  /// stays in [StartupFailed] and no route is constructed.
  Future<void> initialize() async {
    if (_initializing || state is StartupReady) return;
    _initializing = true;
    emit(const StartupInitializing());

    final result = await _catalog.loadSnapshot();
    if (isClosed) return;
    if (result.isFailure) {
      _initializing = false;
      emit(const StartupFailed());
      return;
    }

    // The catalog snapshot is authoritative from here on, so progress may
    // start reading storage and normalizing scores against it. The read is
    // the idempotent initialization request: Home's loadProgress shares the
    // same in-flight operation instead of issuing a second storage read,
    // and Home keeps presenting its own progress loading state until it
    // completes.
    unawaited(_progress.ensureInitialized());

    final router = _createRouter();
    _router = router;
    _environment.attachRouter(router);
    _initializing = false;
    emit(StartupReady(router));
  }

  @override
  Future<void> close() async {
    // Single ownership: the router created by this cubit is disposed by it,
    // so container reset stays deterministic whether startup failed
    // (no router), retried, or succeeded.
    _router?.dispose();
    await super.close();
  }
}
