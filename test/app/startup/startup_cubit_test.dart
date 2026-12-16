import 'dart:async';

import 'package:devmate/app/startup/startup_cubit.dart';
import 'package:devmate/app/startup/startup_state.dart';
import 'package:devmate/core/errors/app_failure.dart';
import 'package:devmate/core/platform/app_environment.dart';
import 'package:devmate/core/result/result.dart';
import 'package:devmate/features/catalog/domain/entities/catalog_snapshot.dart';
import 'package:devmate/features/catalog/domain/entities/interview_topic.dart';
import 'package:devmate/features/catalog/domain/repositories/catalog_reader.dart';
import 'package:devmate/features/training/domain/entities/training_progress.dart';
import 'package:devmate/features/training/domain/repositories/progress_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shared event log proving catalog initialization completes before progress
/// initialization starts.
typedef EventLog = List<String>;

class _ControlledCatalog implements CatalogReader {
  _ControlledCatalog(this.events);

  final EventLog events;
  Result<void> loadResult = Result.voidSuccess();
  Completer<void>? loadGate;
  int loadCalls = 0;

  @override
  Future<Result<void>> loadSnapshot() async {
    loadCalls++;
    events.add('catalog:start');
    final gate = loadGate;
    if (gate != null) await gate.future;
    events.add('catalog:end');
    return loadResult;
  }

  @override
  List<InterviewTopic> get topics => const [];

  @override
  CatalogSnapshot get snapshot => CatalogSnapshot(const []);

  @override
  Stream<void> get updates => const Stream.empty();

  @override
  InterviewTopic? topicById(String id) => null;

  @override
  bool hasTitle(String title) => false;

  @override
  Set<String> get knownQuestionIds => const {};

  @override
  CatalogInitialization get initialization => CatalogInitialization.loaded;
}

class _ControlledProgress implements ProgressReader {
  _ControlledProgress(this.events);

  final EventLog events;
  Result<void> loadResult = Result.voidSuccess();
  int loadCalls = 0;

  @override
  Future<Result<void>> load() async {
    loadCalls++;
    events.add('progress:start');
    return loadResult;
  }

  @override
  Future<Result<void>> ensureInitialized() => load();

  @override
  TrainingProgress get progress => TrainingProgress.empty;

  @override
  Stream<TrainingProgress> get updates => const Stream.empty();
}

class _RecordingEnvironment implements AppEnvironment {
  final List<GoRouter> attached = [];

  @override
  void attachRouter(GoRouter router) => attached.add(router);

  @override
  bool get isTelegram => false;

  @override
  ValueListenable<ThemeMode?> get preferredTheme => ValueNotifier(null);

  @override
  void ready() {}

  @override
  void dispose() {}
}

/// Real-router factory recording every creation, so "exactly once" can be
/// asserted without subclassing GoRouter.
class _RouterFactory {
  final List<GoRouter> created = [];

  GoRouter create() {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const SizedBox.shrink(),
        ),
      ],
    );
    created.add(router);
    return router;
  }
}

/// A disposed router refuses change listeners with a FlutterError.
void _expectDisposed(GoRouter router) {
  expect(
    () => router.routeInformationProvider.addListener(() {}),
    throwsFlutterError,
  );
}

void main() {
  test('successful startup loads the catalog before progress and creates and attaches one router', () async {
    final events = <String>[];
    final catalog = _ControlledCatalog(events);
    final progress = _ControlledProgress(events);
    final environment = _RecordingEnvironment();
    final routers = _RouterFactory();
    final cubit = StartupCubit(
      catalog: catalog,
      progress: progress,
      environment: environment,
      createRouter: routers.create,
    );
    final states = <StartupState>[];
    cubit.stream.listen(states.add);

    await cubit.initialize();
    // Let the broadcast stream deliver the emitted states.
    await Future<void>.delayed(Duration.zero);

    // Typed result observed: one catalog attempt, then progress, in order.
    expect(events, ['catalog:start', 'catalog:end', 'progress:start']);
    expect(catalog.loadCalls, 1);
    expect(progress.loadCalls, 1);
    expect(routers.created, hasLength(1));
    expect(environment.attached, hasLength(1));
    final ready = cubit.state;
    expect(ready, isA<StartupReady>());
    expect(
      identical((ready as StartupReady).router, environment.attached.single),
      isTrue,
    );
    expect(states, [isA<StartupInitializing>(), isA<StartupReady>()]);
    await cubit.close();
    _expectDisposed(routers.created.single);
  });

  test(
    'failed catalog initialization blocks progress and router creation',
    () async {
      final events = <String>[];
      final catalog = _ControlledCatalog(events)
        ..loadResult = const Result.failure(StorageFailure.read());
      final progress = _ControlledProgress(events);
      final environment = _RecordingEnvironment();
      final routers = _RouterFactory();
      final cubit = StartupCubit(
        catalog: catalog,
        progress: progress,
        environment: environment,
        createRouter: routers.create,
      );

      await cubit.initialize();

      expect(cubit.state, isA<StartupFailed>());
      expect(events, ['catalog:start', 'catalog:end']);
      expect(progress.loadCalls, 0);
      expect(routers.created, isEmpty);
      expect(environment.attached, isEmpty);
      await cubit.close();
    },
  );

  test('retry after failure reuses the same dependencies and creates the router exactly once', () async {
    final catalog = _ControlledCatalog(<String>[]);
    final progress = _ControlledProgress(<String>[]);
    final environment = _RecordingEnvironment();
    final routers = _RouterFactory();
    final cubit = StartupCubit(
      catalog: catalog,
      progress: progress,
      environment: environment,
      createRouter: routers.create,
    );

    catalog.loadResult = const Result.failure(StorageFailure.read());
    await cubit.initialize();
    expect(cubit.state, isA<StartupFailed>());

    catalog.loadResult = Result.voidSuccess();
    await cubit.initialize();
    expect(cubit.state, isA<StartupReady>());

    // The retry went through the same catalog instance, and the router
    // was created and attached exactly once across both attempts.
    expect(catalog.loadCalls, 2);
    expect(progress.loadCalls, 1);
    expect(routers.created, hasLength(1));
    expect(environment.attached, hasLength(1));
    await cubit.close();
    _expectDisposed(routers.created.single);
  });

  test(
    'repeated failures stay failed and a later retry can still succeed',
    () async {
      final catalog = _ControlledCatalog(<String>[])
        ..loadResult = const Result.failure(StorageFailure.read());
      final progress = _ControlledProgress(<String>[]);
      final environment = _RecordingEnvironment();
      final routers = _RouterFactory();
      final cubit = StartupCubit(
        catalog: catalog,
        progress: progress,
        environment: environment,
        createRouter: routers.create,
      );

      await cubit.initialize();
      await cubit.initialize();
      expect(cubit.state, isA<StartupFailed>());
      expect(catalog.loadCalls, 2);
      expect(progress.loadCalls, 0);
      expect(routers.created, isEmpty);

      catalog.loadResult = Result.voidSuccess();
      await cubit.initialize();
      expect(cubit.state, isA<StartupReady>());
      expect(progress.loadCalls, 1);
      await cubit.close();
    },
  );

  test('duplicate retry requests while initialization is in progress are suppressed', () async {
    final catalog = _ControlledCatalog(<String>[])
      ..loadGate = Completer<void>();
    final progress = _ControlledProgress(<String>[]);
    final environment = _RecordingEnvironment();
    final routers = _RouterFactory();
    final cubit = StartupCubit(
      catalog: catalog,
      progress: progress,
      environment: environment,
      createRouter: routers.create,
    );

    final first = cubit.initialize();
    // The gate holds the first attempt open; a second request must not
    // queue a second catalog read.
    final second = cubit.initialize();
    expect(catalog.loadCalls, 1);

    catalog.loadGate!.complete();
    await first;
    await second;
    expect(catalog.loadCalls, 1);
    expect(progress.loadCalls, 1);
    expect(cubit.state, isA<StartupReady>());
    await cubit.close();
  });

  test('initializing after readiness does not re-read the catalog or rebuild the router', () async {
    final catalog = _ControlledCatalog(<String>[]);
    final progress = _ControlledProgress(<String>[]);
    final environment = _RecordingEnvironment();
    final routers = _RouterFactory();
    final cubit = StartupCubit(
      catalog: catalog,
      progress: progress,
      environment: environment,
      createRouter: routers.create,
    );

    await cubit.initialize();
    await cubit.initialize();

    expect(cubit.state, isA<StartupReady>());
    expect(catalog.loadCalls, 1);
    expect(progress.loadCalls, 1);
    expect(routers.created, hasLength(1));
    await cubit.close();
  });

  test('a failed progress load does not block startup readiness', () async {
    final catalog = _ControlledCatalog(<String>[]);
    final progress = _ControlledProgress(<String>[])
      ..loadResult = const Result.failure(StorageFailure.read());
    final environment = _RecordingEnvironment();
    final routers = _RouterFactory();
    final cubit = StartupCubit(
      catalog: catalog,
      progress: progress,
      environment: environment,
      createRouter: routers.create,
    );

    await cubit.initialize();
    // Progress failures stay on Home's own retry path; startup readiness
    // only requires the catalog snapshot.
    expect(cubit.state, isA<StartupReady>());
    await cubit.close();
  });

  test(
    'closing a failed startup cubit creates no router and stays deterministic',
    () async {
      final catalog = _ControlledCatalog(<String>[])
        ..loadResult = const Result.failure(StorageFailure.read());
      final progress = _ControlledProgress(<String>[]);
      final environment = _RecordingEnvironment();
      final routers = _RouterFactory();
      final cubit = StartupCubit(
        catalog: catalog,
        progress: progress,
        environment: environment,
        createRouter: routers.create,
      );

      await cubit.initialize();
      await cubit.close();
      expect(routers.created, isEmpty);
      expect(cubit.isClosed, isTrue);
    },
  );
}
