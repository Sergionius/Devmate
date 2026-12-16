<!-- ralphex-base: 513931a912d36785190e8a92923246109dfb6f3c -->

# Finish Clean Architecture Migration and Fix Architectural Violations

<!-- plan-slug: finish-clean-architecture-migration-and-fix-boundary-violations -->

## Goal

Complete the architectural migration started in `docs/plans/2026-12-15-complete-clean-architecture-and-enforce-feature-isolation.md` by addressing the remaining implementation gaps identified during the subsequent architecture audit.

Prevent potential user data loss during initialization, remove remaining legacy APIs and obsolete Cubits, establish consistent Bloc-based presentation patterns, eliminate business logic from widgets, complete typed failure handling, simplify application composition, and strengthen automated architectural enforcement.

Preserve existing application functionality, visual appearance, navigation, AI capabilities, persisted data, and supported platforms, except for the explicitly approved introduction of a blocking startup error screen with a Retry action when catalog initialization fails.

The resulting codebase must consistently follow the architectural conventions it documents and automatically detect meaningful regressions.

## Context

The previous migration established a feature-first architecture with Domain contracts, repository implementations, Freezed states, Cubits, Injectable dependency registration, GoRouter navigation, and automated architecture checks.

However, a subsequent audit identified several remaining inconsistencies despite all implementation tasks in the previous plan being marked complete.

### Current implementation gaps

- `bootstrap.dart` calls `catalog.load()`, which discards the typed result returned by `loadSnapshot()`.
- Progress initialization can proceed against an incomplete catalog after a catalog storage read failure.
- Catalog mutations can operate on an incomplete initial snapshot and potentially overwrite previously persisted user data.
- Progress is loaded independently by bootstrap and HomeCubit, causing redundant storage reads.
- `PracticeScreen` directly consumes `ProgressReader`, subscribes to repository updates, and evaluates the business rule determining whether AI discussion completed a question.
- `ProgressReader` is unnecessarily provided through both `DevmateApp` and the practice route.
- `CatalogCubit` and `TrainingCubit` remain in the source tree despite no longer being used by production screens.
- `CatalogRepository` exposes legacy exception-based operations alongside the newer typed `CatalogReader`, `CatalogEditor`, and `CatalogTransfer` contracts.
- Several Cubits convert typed failures back into exceptions and subsequently reduce them to nullable values or booleans.
- `SendChatMessage` catches every thrown object, including unexpected programming errors.
- Some screens continue using ViewModel-style state-forwarding getters instead of consuming immutable Bloc states.
- Several `BlocBuilder` instances explicitly receive a Cubit already available through an ancestor `BlocProvider`.
- `ChatRouteContent` duplicates chat scenario information through `_ChatRouteKind`, nullable fields, forced null assertions, and placeholder values.
- `PracticeScreen` uses `Navigator.pop` to close a GoRouter-managed page.
- Catalog and progress repositories are manually registered in bootstrap despite the existing Injectable infrastructure.
- The router contains presentation composition, route declarations, and shared routing infrastructure in a single file.
- The architecture checker relies partly on regular expressions and incomplete dependency restrictions.
- The checker accepts deliberately invalid Domain dependencies and public repository forwarding under alternative getter names.

### Existing technology and conventions

Retain the existing packages and infrastructure:

- `bloc`
- `flutter_bloc`
- `get_it`
- `injectable`
- `injectable_generator`
- `freezed`
- `freezed_annotation`
- `build_runner`
- `go_router`
- `analyzer`
- `bloc_test`
- `mocktail`
- Flutter `gen-l10n`

Reuse the existing typed failure infrastructure:

- `lib/core/result/result.dart`
- `lib/core/errors/app_failure.dart`
- `lib/core/errors/failure_localization.dart`

Reuse the existing application composition infrastructure:

- `lib/app/bootstrap.dart`
- `lib/app/app.dart`
- `lib/app/router.dart`
- `lib/app/di/injection.dart`
- `lib/app/di/external_module.dart`
- `lib/app/di/injection.config.dart`

### Architectural direction

The intended dependency flow is:

```text
Application Composition
        │
        ▼
   BlocProvider
        │
        ▼
 Screen / Widget
        │
        ▼
      Cubit
        │
        ▼
 Domain Operations
        │
        ▼
 Repository Contracts
        ▲
        │
 Repository Implementations
        │
        ▼
    Datasources
```

A Cubit may consume a narrow Domain repository contract directly when no additional business policy or coordination is required.

Widgets must not bypass their Cubit to read repositories, perform business mutations, coordinate multiple Domain operations, or evaluate business completion rules.

Cross-feature dependencies remain restricted to public Domain contracts.

The application composition root is the only location permitted to assemble implementations from multiple features and resolve dependencies from GetIt.

### Approved startup failure behavior

When initial catalog loading fails:

- Show a blocking, localized startup error screen.
- Provide an explicit Retry action.
- Do not expose the normal application routes until catalog initialization succeeds.
- Do not initialize progress against an incomplete catalog.
- Do not permit catalog or progress mutations based on unread storage.
- Preserve all persisted data.
- Retry using the existing application dependencies rather than rebuilding the entire dependency container.
- Resume normal application startup after successful initialization.

Do not introduce a read-only fallback or automatic retry loop.

### Current verification baseline

The architecture audit established the following baseline on the current implementation:

- `flutter analyze --no-pub` completed without issues.
- Dart formatting reported no changes across 223 files.
- The architecture checker accepted 143 production Dart files.
- The offline automated suite passed 410 tests with one skip.
- The existing Chrome keyboard scenario passed.
- A deliberately invalid architecture fixture containing `dart:io`, `go_router`, and a publicly forwarded repository was incorrectly accepted.

Treat these results as a baseline for comparison, not as proof that the remaining architectural requirements are satisfied.

## Scope

- Safe catalog initialization and explicit startup failure recovery.
- Prevention of destructive writes against incompletely initialized repositories.
- Deduplicated progress initialization with explicit retry and reload semantics.
- Consistent typed catalog repository APIs.
- Removal of obsolete Catalog and Training presentation components.
- Migration of practice business rules and progress observation into Domain and Cubit.
- Removal of unnecessary repository providers from the widget tree.
- Consistent Bloc-based state consumption across feature screens.
- Removal of redundant state-forwarding getters and obsolete ViewModel terminology.
- Consistent typed failure handling across the audited application workflows.
- Explicit separation of expected failures from unexpected programming errors.
- Type-safe chat route presentation models without invalid nullable combinations.
- Consistent navigation through GoRouter for application pages.
- Injectable-managed production repositories with explicit runtime configuration and ownership.
- Simplification and organization of application composition and routing.
- Stronger architecture enforcement based on Dart syntax and resolved types where necessary.
- Regression tests, compatibility verification, and updated architecture documentation.

## Out of Scope

- Redesigning existing application screens or changing established interaction behavior.
- Introducing new features, training modes, AI providers, or search providers.
- Changing XP values, assessment rules, or training eligibility.
- Changing question catalog content.
- Changing persisted storage schemas, storage keys, or backup format versions.
- Replacing SharedPreferences, secure storage, Sembast, GoRouter, Bloc, GetIt, Injectable, or Freezed.
- Introducing additional state-management, navigation, or dependency-injection frameworks.
- Replacing Flutter localization or the existing design system.
- Changing platform-specific dependency management or build configuration.
- Introducing automatic startup retries or a read-only application mode.
- Replacing legitimate modal Navigator operations with GoRouter calls.
- Removing every null assertion mechanically regardless of whether an invariant is already guaranteed.
- Introducing use cases that merely forward trivial repository operations.
- Rewriting working features solely to achieve uniform file sizes or reduce import counts.

## Implementation Steps

### Task 1: Establish regression coverage and inventory remaining architectural dependencies

**Files:**
- Inspect: `ARCHITECTURE.md`
- Inspect: `CONTRIBUTING.md`
- Inspect: `docs/adr/0007-feature-first-clean-architecture-and-cubit.md`
- Inspect: `docs/plans/2026-12-15-complete-clean-architecture-and-enforce-feature-isolation.md`
- Inspect: `pubspec.yaml`
- Inspect: `analysis_options.yaml`
- Inspect: `.github/workflows/ci.yml`
- Inspect: `lib/main.dart`
- Inspect: `lib/app/`
- Inspect: `lib/features/`
- Inspect: `tools/check_architecture.dart`
- Inspect: `test/`
- Inspect: `integration_test/app_smoke_test.dart`

- [x] Verify the current analyzer, formatting, architecture checker, and non-manual automated test baseline.
- [x] Inventory all production and test references to `CatalogCubit`, `CatalogState`, `TrainingCubit`, `TrainingState`, and their associated error types.
- [x] Inventory consumers of legacy catalog methods alongside consumers of `CatalogReader`, `CatalogEditor`, and `CatalogTransfer`.
- [x] Identify every production and test implementation of `ProgressReader`, `ProgressRepository`, and related narrow progress capabilities.
- [x] Trace catalog initialization, repository mutation queues, progress initialization, backup operations, AI progress tools, and Home retry behavior.
- [x] Distinguish application startup initialization from deliberate storage refresh operations that must continue reading persisted data.
- [x] Inventory repository access from screens, widgets, dialog builders, and route definitions.
- [x] Identify redundant Cubit state-forwarding getters, duplicate Bloc providers, explicit BlocBuilder instances, and obsolete ViewModel terminology.
- [x] Trace expected failure handling through AI Settings, Chat, Chat History, Backup, Settings, and Vacancy.
- [x] Inventory application page navigation separately from modal dialog, popup, and bottom-sheet dismissal.
- [x] Verify existing route paths, runtime parameters, deep-link behavior, and test harness ownership before restructuring composition.
- [x] Identify the existing automated tests that protect each behavior affected by subsequent tasks.
- [x] Keep subsequent tasks independently compilable by updating changed interfaces, generated files, test doubles, and all affected consumers together.

### Task 2: Prevent catalog mutations against an uninitialized or failed snapshot

**Files:**
- Modify: `lib/features/catalog/domain/repositories/catalog_reader.dart`
- Modify: `lib/features/catalog/domain/repositories/catalog_repository.dart`
- Modify: `lib/features/catalog/data/repositories/catalog_repository_impl.dart`
- Modify: `lib/features/catalog/data/datasources/user_topics_local_datasource.dart` where necessary to preserve read failure distinctions
- Modify: `lib/core/errors/app_failure.dart` only if an existing failure cannot represent the required distinction
- Modify: `test/data/topic_catalog_test.dart`
- Modify: `test/features/catalog/catalog_contracts_test.dart`
- Modify: `test/features/backup/backup_repository_impl_test.dart`
- Modify: affected persistent catalog fixtures identified in Task 1
- Create: `test/features/catalog/catalog_initialization_test.dart`

- [x] Define explicit catalog initialization semantics that distinguish an unread snapshot, a successful load, and a failed initial load.
- [x] Preserve the existing behavior of intentionally in-memory catalog repositories used by isolated tests.
- [x] Establish a repository-level initialization barrier using the existing serialized mutation infrastructure.
- [x] Prevent mutations, destructive transfers, resets, and replacement operations from operating on an unread persistent catalog.
- [x] Ensure a storage read failure cannot be interpreted as a successfully loaded empty user catalog.
- [x] Distinguish an absent storage record from an inaccessible storage record.
- [x] Distinguish undecodable persisted catalog documents from legitimately empty documents where treating corruption as empty could cause destructive overwrites.
- [x] Preserve existing supported legacy record formats and tolerant handling of individually invalid entries where compatibility requires it.
- [x] Read user topics, extra questions, and catalog overrides into temporary values before replacing the published snapshot.
- [x] Publish a new catalog snapshot only after all required reads have succeeded.
- [x] Preserve the previous successfully loaded snapshot if a subsequent refresh fails.
- [x] Define explicit retry behavior after a failed initial read.
- [x] Prevent overlapping initialization attempts from publishing inconsistent snapshots.
- [x] Keep mutation ordering deterministic and avoid recursively waiting on the same mutation queue.
- [x] Ensure failed initialization does not silently permit export or backup operations based on incomplete catalog data.
- [x] Add controlled datasource tests for delayed initialization, read failure at each storage stage, queued mutations, failed initialization followed by retry, and refresh failure after a successful load.
- [x] Verify that existing persisted user topics, extra questions, and overrides remain untouched after an unsuccessful initialization attempt.

### Task 3: Introduce blocking startup failure handling with an explicit Retry action

**Files:**
- Modify: `lib/main.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/app.dart`
- Modify: `lib/app/router.dart` where startup ownership requires adjustment
- Modify: `lib/app/di/injection.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/di/injection.config.dart` through code generation
- Modify: `lib/core/platform/app_environment.dart` only where lifecycle ownership requires adjustment
- Modify: `lib/l10n/app_en.arb`
- Modify: `lib/l10n/app_ru.arb`
- Modify: generated localization files through `flutter gen-l10n`
- Modify: `test/support/test_app.dart`
- Modify: `test/support/test_dependencies.dart`
- Modify: `test/app/di/injection_test.dart`
- Modify: `test/widget_test.dart`
- Modify: `integration_test/app_smoke_test.dart`
- Create: `lib/app/startup/startup_cubit.dart`
- Create: `lib/app/startup/startup_state.dart`
- Create: `lib/app/startup/startup_error_screen.dart`
- Create: `test/app/startup/startup_cubit_test.dart`
- Create: `test/app/startup/startup_error_screen_test.dart`

- [x] Replace the ignored catalog initialization result in bootstrap with an explicitly observed typed operation.
- [x] Introduce a small application-level startup state representing initialization in progress, catalog initialization failure, and successful readiness.
- [x] Keep startup business coordination outside widget build methods and route builders.
- [x] Create the startup Cubit through application composition and define a single owner for its lifetime.
- [x] Preserve loading saved preferences before selecting the built-in catalog language.
- [x] Keep application dependency configuration separate from retryable catalog initialization.
- [x] Ensure the initial catalog attempt completes successfully before starting progress initialization.
- [x] Prevent normal application routes from being constructed against an incomplete catalog.
- [x] Preserve the existing successful startup experience without adding unnecessary intermediate screens or visible loading delays.
- [x] Display a blocking error screen when catalog initialization fails.
- [x] Use existing design-system components, application theme, saved locale, and English and Russian Flutter localization strings.
- [x] Provide a clear explanation that application data could not be loaded and a localized Retry action.
- [x] Do not display raw exception messages, storage details, or sensitive diagnostics.
- [x] Disable or suppress duplicate retry requests while initialization is in progress.
- [x] Retry catalog initialization using the existing application dependencies without repeating container registration.
- [x] Resume normal application startup automatically after a successful explicit retry.
- [x] Preserve the initially requested route or deep link while startup is blocked.
- [x] Prevent browser navigation, platform back handling, or deep links from bypassing the startup error state.
- [x] Create and attach the normal application router exactly once after readiness, or retain an equivalent single-router ownership model that prevents premature feature construction.
- [x] Preserve Telegram host initialization and call `ready()` exactly once after the first usable rendered frame, including a startup failure frame.
- [x] Keep application teardown and test container reset deterministic when initialization fails, retries, or succeeds.
- [x] Test failed startup, repeated failures, successful retry, prevented duplicate retry, preserved locale and theme, and retained initial navigation intent.
- [x] Verify through controlled dependencies that progress loading and feature mutations never begin before successful catalog initialization.

### Task 4: Deduplicate progress initialization and separate it from deliberate reloads

**Files:**
- Modify: `lib/features/training/domain/repositories/progress_repository.dart`
- Modify: `lib/features/training/data/repositories/progress_repository_impl.dart`
- Modify: `lib/features/training/presentation/cubit/training_cubit.dart` while it remains in use by tests
- Modify: `lib/features/home/presentation/cubit/home_cubit.dart`
- Modify: `lib/features/home/presentation/cubit/home_state.dart` if required
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `lib/features/chat/data/datasources/chat_tools.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/startup/startup_cubit.dart`
- Modify: `lib/app/router.dart`
- Modify: `test/support/fake_progress_repository.dart`
- Modify: `test/features/training/training_cubit_test.dart`
- Modify: `test/features/home/home_cubit_test.dart`
- Modify: `test/features/backup/backup_repository_impl_test.dart`
- Modify: `test/data/chat_tools_test.dart`
- Modify: affected progress repository callers and test doubles identified in Task 1

- [x] Introduce an explicit idempotent progress initialization capability such as `ensureInitialized()`.
- [x] Retain a clearly distinguished operation for deliberate storage reloads where existing behavior requires them.
- [x] Ensure multiple simultaneous initialization requests share the same in-flight operation.
- [x] Return the existing successful initialization result without rereading storage unnecessarily.
- [x] Clear failed in-flight initialization state so an explicit retry can attempt a new read.
- [x] Preserve the existing progress mutation queue and persistence-before-publication guarantees.
- [x] Ensure progress initialization never races with queued answer recording, reset, restore, or merge operations.
- [x] Preserve the requirement that progress is normalized only against a successfully initialized catalog.
- [x] Keep the existing Home progress error and retry experience separate from the newly introduced blocking catalog error.
- [x] Remove redundant initial storage reads caused by bootstrap and Home initialization.
- [x] Ensure Home can still observe an in-progress initialization and present its existing progress loading state.
- [x] Preserve intentional refresh behavior for backup creation, restoration safeguards, and AI progress queries where a fresh storage read is required.
- [x] Avoid implicit destructive recovery after progress read failures.
- [x] Verify that a failed refresh does not replace a previously published durable snapshot with empty progress.
- [x] Test concurrent initialization requests, one successful startup read, explicit retry, deliberate reload, queued mutations, and backup ordering.
- [x] Verify existing XP limits, improvement rules, duplicate-action handling, and deleted-question protection remain unchanged.

### Task 5: Move practice progress observation and completion rules out of PracticeScreen

**Files:**
- Modify: `lib/features/practice/presentation/cubit/practice_cubit.dart`
- Modify: `lib/features/practice/presentation/cubit/practice_state.dart`
- Modify: `lib/features/practice/presentation/cubit/practice_state.freezed.dart` through code generation
- Modify: `lib/features/practice/presentation/screens/practice_screen.dart`
- Modify: `lib/features/training/domain/entities/training_progress.dart`
- Modify: `lib/app/app.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/app/di/injection.config.dart` through code generation
- Modify: `test/features/practice/practice_cubit_test.dart`
- Modify: `test/ui/practice_discuss_test.dart`
- Modify: `test/visual_test.dart`
- Modify: `test/support/test_app.dart`
- Modify: `test/app/di/injection_test.dart`
- Modify: `integration_test/app_smoke_test.dart`

- [x] Inject `ProgressReader` into `PracticeCubit` alongside the existing `QuestionAnswerRecorder` capability.
- [x] Preserve Injectable runtime parameters for the practice topic and initial question index.
- [x] Initialize practice state from the authoritative shared progress snapshot.
- [x] Subscribe to progress updates inside `PracticeCubit`.
- [x] Expose the XP information required by the screen through immutable `PracticeState`.
- [x] Preserve current practice stage, question index, saving state, and assessment outcome when progress updates arrive.
- [x] Cancel the progress subscription when the route-scoped Cubit closes.
- [x] Encapsulate the existing maximum-score completion rule in Training Domain rather than duplicating the numeric threshold inside a widget.
- [x] Replace unconditional `completeFromChat()` behavior with a Cubit command that validates the relevant question against authoritative progress.
- [x] Preserve completion only when the current question satisfies the existing required score.
- [x] Ensure progress updates for unrelated questions cannot complete the active practice question.
- [x] Prevent stale chat-return callbacks from completing a different or already advanced question.
- [x] Keep navigation to Chat, text controllers, focus, scrolling, and presentation-only effects in `PracticeScreen`.
- [x] Remove direct `ProgressReader` access and repository `StreamBuilder` usage from `PracticeScreen`.
- [x] Render XP from Bloc state using `BlocBuilder` or `BlocSelector` as appropriate.
- [x] Remove the redundant route-level `RepositoryProvider<ProgressReader>`.
- [x] Remove the application-level `RepositoryProvider<ProgressReader>` after verifying that no other production widget consumes it.
- [x] Remove the obsolete `progress` constructor parameter and field from `DevmateApp`.
- [x] Update bootstrap, the application test harness, and integration tests to resolve progress through the appropriate test or application composition boundary rather than exposing it through `DevmateApp`.
- [x] Update every direct `PracticeCubit` constructor call in tests.
- [x] Remove test-only dependencies on `TrainingCubit` from practice and visual scenarios.
- [x] Verify self-assessment, comparison, rewrite, next-question behavior, AI completion, non-completing AI discussions, failed persistence, and XP updates.
- [x] Verify the practice screen remains functional when the progress repository publishes updates from AI tools, backup restoration, or another consumer.

### Task 6: Remove obsolete CatalogCubit and TrainingCubit implementations

**Files:**
- Remove: `lib/features/catalog/presentation/cubit/catalog_cubit.dart`
- Remove: `lib/features/catalog/presentation/cubit/catalog_state.dart`
- Remove: `lib/features/catalog/presentation/cubit/catalog_state.freezed.dart`
- Remove: `lib/features/training/presentation/cubit/training_cubit.dart`
- Remove: `lib/features/training/presentation/cubit/training_state.dart`
- Remove: `lib/features/training/presentation/cubit/training_state.freezed.dart`
- Migrate: `test/features/catalog/catalog_cubit_test.dart` → `test/features/catalog/catalog_repository_impl_test.dart`
- Migrate: `test/features/training/training_cubit_test.dart` → `test/features/training/progress_repository_impl_test.dart`
- Modify: `test/data/topic_catalog_test.dart` (receives the catalog-shape test orphaned in `training_cubit_test.dart`)
- Modify: `test/features/home/home_cubit_test.dart`
- Modify: `test/features/training/topic_cubit_test.dart`
- Modify: `test/features/practice/practice_cubit_test.dart`
- Modify: `test/ui/practice_discuss_test.dart`
- Modify: `test/visual_test.dart`
- Modify: remaining callers identified in Task 1

- [x] Confirm that production startup, progress retry, topic progress, catalog observation, answer recording, and editing responsibilities are covered by active repositories and feature Cubits.
- [x] Identify valuable behavioral tests currently exercised through obsolete Cubits.
- [x] Move catalog persistence, mutation ordering, initialization, and failure tests to the active catalog repository implementation.
- [x] Move progress initialization, concurrency, persistence, duplicate-action, XP, and failure tests to the active progress repository implementation.
- [x] Move remaining presentation-specific assertions to HomeCubit, TopicCubit, PracticeCubit, or EditTopicCubit tests as appropriate.
- [x] Remove tests that exclusively assert obsolete forwarding behavior without discarding meaningful product coverage.
- [x] Delete obsolete Cubit implementations, states, generated files, and unused error declarations.
- [x] Remove stale imports, comments, and references suggesting that an application-scoped TrainingCubit or CatalogCubit still owns shared data.
- [x] Verify there are no remaining production or test references to the deleted declarations.
- [x] Regenerate affected generated outputs and verify that deleted declarations are not recreated.

### Task 7: Consolidate catalog operations into a single typed public API

**Files:**
- Modify: `lib/features/catalog/domain/repositories/catalog_repository.dart`
- Modify: `lib/features/catalog/domain/repositories/catalog_reader.dart`
- Modify: `lib/features/catalog/domain/repositories/catalog_editor.dart`
- Modify: `lib/features/catalog/domain/repositories/catalog_transfer.dart`
- Modify: `lib/features/catalog/data/repositories/catalog_repository_impl.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/startup/startup_cubit.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `test/data/topic_catalog_test.dart`
- Modify: `test/features/catalog/catalog_contracts_test.dart`
- Modify: `test/features/catalog/catalog_repository_impl_test.dart`
- Modify: `test/features/catalog/catalog_initialization_test.dart`
- Modify: `test/features/catalog/edit_topic_cubit_test.dart`
- Modify: `test/features/home/home_cubit_test.dart`
- Modify: `test/features/search/search_cubit_test.dart`
- Modify: `test/features/training/topic_cubit_test.dart`
- Modify: `test/features/training/progress_repository_impl_test.dart`
- Modify: `test/app/di/injection_test.dart`
- Modify: `test/widget_test.dart`
- Modify: `test/ui/settings_screen_test.dart`
- Modify: `test/ui/topic_screen_test.dart`
- Modify: `test/ui/edit_topic_screen_test.dart`
- Modify: `test/ui/vacancy_view_model_test.dart`
- Modify: additional legacy catalog callers identified in Task 1

- [x] Retain `CatalogRepository` only as the aggregate contract combining the narrow catalog capabilities where required by application composition.
- [x] Remove legacy public exception-based operations from the aggregate Domain interface.
- [x] Remove the legacy `load()` wrapper that discards `loadSnapshot()` failures.
- [x] Make `loadSnapshot()` the explicit typed catalog-loading operation.
- [x] Replace public `addUserTopic` calls with `createTopic`.
- [x] Replace public `addQuestionsToTopic` calls with `appendQuestions`.
- [x] Replace public `updateQuestion` calls with `editQuestion`.
- [x] Replace public `deleteQuestion` calls with `removeQuestion`.
- [x] Replace public `updateTopicMeta` calls with `editTopic`.
- [x] Replace public catalog `reset()` calls with `resetCatalog()`.
- [x] Convert implementation-only mutation helpers to private methods where they remain useful.
- [x] Preserve narrow interfaces for consumers that only need reading, editing, or transfer capabilities.
- [x] Handle expected validation and missing-entity failures explicitly rather than using broad programming-error catches as validation control flow.
- [x] Preserve serialized mutation ordering, title conflict handling, ID generation, overrides, and extra questions.
- [x] Ensure merge operations propagate individual failures rather than silently continuing after unsuccessful typed operations.
- [x] Preserve partial-persistence reporting for operations that write multiple catalog documents.
- [x] Avoid nested queue operations that could deadlock during merge or replacement.
- [x] Update test fixtures to explicitly unwrap successful typed results or assert expected failures through existing test conventions.
- [x] Verify that no production caller can accidentally select a legacy throwing API instead of the typed contract.
- [x] Verify compatibility with existing catalog persistence, question import, backup replacement, backup merge, and application initialization.

### Task 8: Complete Injectable ownership of production catalog and progress repositories

**Files:**
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/di/injection.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/di/injection.config.dart` through code generation
- Modify: `lib/features/catalog/data/repositories/catalog_repository_impl.dart` where construction or disposal annotations are required
- Modify: `lib/features/training/data/repositories/progress_repository_impl.dart` where construction or disposal annotations are required
- Modify: `lib/app/startup/startup_cubit.dart`
- Modify: `test/support/test_dependencies.dart`
- Modify: `test/support/test_app.dart`
- Modify: `test/app/di/injection_test.dart`
- Modify: `test/app/startup/startup_cubit_test.dart`

- [x] Move production catalog and progress repository construction into Injectable-managed application composition.
- [x] Register the authoritative catalog and progress repository implementations against their aggregate Domain interfaces.
- [x] Keep the production registrations separate from test-environment repository overrides.
- [x] Resolve the selected catalog language through an application-owned runtime configuration or equivalent lazy composition mechanism initialized after preference loading.
- [x] Keep Flutter locale resolution and generated catalog selection outside Domain.
- [x] Ensure generated registration does not eagerly construct the catalog before saved settings are available.
- [x] Ensure progress receives the same authoritative `CatalogReader` used by the rest of the application.
- [x] Retain narrow interface bindings as aliases of the same authoritative repository instances.
- [x] Remove manual production `registerSingleton<CatalogRepository>` and `registerSingleton<ProgressRepository>` calls from bootstrap.
- [x] Remove obsolete `ignoreUnregisteredTypesInPackages` exceptions for catalog and progress contracts once generated registrations resolve them.
- [x] Preserve legitimate external platform dependency configuration and test-specific overrides.
- [x] Register repository disposal exactly once against the owning registration rather than each narrow alias.
- [x] Preserve disposal ordering, pending mutation completion, stream closure, and independent test container resets.
- [x] Regenerate Injectable configuration and verify the resulting production and test dependency graphs.
- [x] Test identity across all catalog and progress capability aliases.
- [x] Test that separate route-scoped Cubit resolutions remain independent while sharing authoritative repositories.
- [x] Verify bootstrap no longer constructs application-owned catalog or progress Data implementations directly.

### Task 9: Standardize typed failures in AI Settings, Settings, and Chat History

**Files:**
- Modify: `lib/core/result/result.dart` only if shared result operations are genuinely missing
- Modify: `lib/core/errors/app_failure.dart`
- Modify: `lib/core/errors/failure_localization.dart`
- Modify: `lib/features/ai_settings/presentation/cubit/ai_settings_cubit.dart`
- Modify: `lib/features/ai_settings/presentation/cubit/ai_settings_state.dart`
- Modify: `lib/features/ai_settings/presentation/screens/ai_settings_screen.dart`
- Modify: `lib/features/ai_settings/data/repositories/llm_settings_repository.dart`
- Modify: `lib/features/settings/data/repositories/preferences_repository_impl.dart`
- Modify: `lib/features/settings/presentation/cubit/settings_cubit.dart`
- Modify: `lib/features/settings/presentation/screens/settings_screen.dart`
- Modify: `lib/features/chat_history/presentation/cubit/chat_history_cubit.dart`
- Modify: `lib/features/chat_history/presentation/cubit/chat_history_state.dart`
- Modify: `lib/features/chat_history/presentation/screens/chat_history_screen.dart`
- Modify: `lib/l10n/app_en.arb` where required
- Modify: `lib/l10n/app_ru.arb` where required
- Modify: affected generated states and localization outputs through their generators
- Modify: `test/core/result_test.dart`
- Modify: `test/features/ai_settings/ai_settings_cubit_test.dart`
- Modify: `test/features/settings/settings_cubit_test.dart`
- Modify: `test/features/chat_history/chat_history_cubit_test.dart`
- Modify: `test/ui/settings_screen_test.dart`
- Modify: `test/ui/chat_history_screen_test.dart`

- [x] Establish a consistent convention for consuming `Success<T>` and `Failure<T>` using Dart pattern matching or existing result helpers.
- [x] Remove conversions from expected typed failures into thrown `AppFailure` objects.
- [x] Remove broad catch blocks used only to translate those same expected failures into booleans or nullable values.
- [x] Return explicit typed outcomes from fallible Cubit commands where callers need success or failure information.
- [x] Reserve nullable results for genuinely absent optional values rather than using them as generic error signals.
- [x] Preserve independently loaded settings preferences and their existing fallback behavior.
- [x] Preserve immediate application of settings changes while retaining explicit persistence failure information.
- [x] Keep AI credential values outside emitted Cubit states, generated string representations, backups, logs, and diagnostics.
- [x] Preserve the ephemeral AI settings form-values mechanism or an equivalent non-state representation.
- [x] Preserve existing provider selection, credentials, connection testing, and independent search-provider configuration.
- [x] Distinguish failed Chat History creation from an intentionally absent or empty conversation.
- [x] Preserve active-operation guards, stale-load protection, and cleanup when Cubits close.
- [x] Catch expected infrastructure failures at the appropriate Data boundary without swallowing unrelated programming errors.
- [x] Keep user-facing failures localized and free of internal exception messages.
- [x] Add regression coverage proving expected failures produce typed outcomes while unexpected `StateError` and equivalent programming errors remain observable.

### Task 10: Correct Chat streaming failure propagation and interruption semantics

**Files:**
- Modify: `lib/features/chat/domain/usecases/send_chat_message.dart`
- Modify: `lib/features/chat/domain/usecases/initialize_chat_session.dart`
- Modify: `lib/features/chat/domain/repositories/chat_session.dart`
- Modify: `lib/features/chat/data/repositories/provider_chat_session.dart`
- Modify: `lib/features/chat/data/datasources/llm_chat_provider.dart` where failure adaptation requires changes
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_state.dart`
- Modify: `lib/features/chat/presentation/screens/chat_screen.dart`
- Modify: `lib/features/vacancy/domain/usecases/generate_vacancy_questions.dart`
- Modify: `lib/features/vacancy/presentation/cubit/vacancy_cubit.dart`
- Modify: `test/support/test_chat_session.dart`
- Modify: `test/features/chat/chat_cubit_test.dart`
- Modify: `test/features/chat/provider_chat_session_test.dart`
- Modify: `test/data/llm_chat_provider_cancel_test.dart`
- Modify: `test/ui/chat_screen_test.dart`
- Modify: `test/ui/chat_view_model_test.dart`
- Modify: `test/ui/vacancy_view_model_test.dart`
- Create: `test/features/chat/send_chat_message_test.dart`

- [x] Trace provider failure events, failed message snapshots, thrown stream errors, cancellation, and persistence failures through the existing session contract.
- [x] Define one consistent distinction between expected provider failures, interrupted generation, persistence failures, and unexpected session programming errors.
- [x] Remove the unconditional `catch (_)` that currently suppresses all errors from `session.send`.
- [x] Preserve expected provider failures through existing typed message information, typed session events, or typed operation failures as appropriate.
- [x] Ensure an unrepresented provider failure cannot become a successful send merely because chat history is absent.
- [x] Propagate unexpected programming errors with their original stack traces.
- [x] Preserve legitimate cancellation and disposal behavior without misclassifying normal interruption as a programming error.
- [x] Ensure unexpected failures clear in-flight presentation state through reliable cleanup before propagating.
- [x] Prevent a generic failed send result from being incorrectly classified as a history persistence failure in `ChatCubit`.
- [x] Preserve pending-message persistence before a new send.
- [x] Preserve retry behavior without duplicating pending messages.
- [x] Preserve final persistence, conditional interrupted-message replacement, and existing interrupted conversation recovery.
- [x] Preserve incremental streaming events and avoid buffering complete responses.
- [x] Preserve cancellation, deferred settings reload, session replacement, and stale asynchronous completion protection.
- [x] Update Vacancy generation where required by shared session failure contract changes.
- [x] Test expected provider failure with and without history, history write failure, cancellation, disposed-session misuse, overlapping send misuse, retry, and unexpected thrown errors.
- [x] Verify that user-visible failures never expose credentials, raw provider payloads, or sensitive diagnostics.

### Task 11: Complete typed backup failure handling and remove exception-based UI control flow

**Files:**
- Modify: `lib/features/backup/domain/entities/backup_failure.dart`
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `lib/features/backup/presentation/cubit/backup_cubit.dart`
- Modify: `lib/features/backup/presentation/cubit/backup_state.dart`
- Modify: `lib/features/backup/presentation/screens/data_settings_screen.dart`
- Modify: `lib/core/errors/failure_localization.dart`
- Modify: `lib/l10n/app_en.arb` where required
- Modify: `lib/l10n/app_ru.arb` where required
- Modify: affected generated states and localization outputs through their generators
- Modify: `test/features/backup/backup_cubit_test.dart`
- Modify: `test/features/backup/backup_repository_impl_test.dart`
- Modify: `test/data/data_transfer_test.dart`
- Modify: `test/ui/settings_screen_test.dart`
- Create: `test/ui/data_settings_screen_test.dart` if no existing widget test covers these operation outcomes

- [x] Remove artificial `StateError` exceptions used to handle expected backup and progress reset failures.
- [x] Consume typed backup command results directly in the presentation layer.
- [x] Keep operation coordination, mutation sequencing, and outcome classification in Backup Domain and BackupCubit.
- [x] Keep file selection, file sharing, clipboard access, dialogs, confirmations, navigation, and haptics in appropriate UI or platform adapters.
- [x] Narrow exception handling around platform adapters to the errors they can legitimately produce.
- [x] Preserve distinctions between invalid input, storage failure, cancellation, unavailable initialization, and potentially partial restoration.
- [x] Ensure operations rejected before any mutation are not reported as partial restoration solely because an operation was requested.
- [x] Preserve conservative partial-failure reporting when a multi-document catalog operation may already have modified storage.
- [x] Preserve the existing sequential restore semantics without claiming transactional rollback.
- [x] Retain guards against overlapping destructive operations.
- [x] Preserve current backup version, question import ID behavior, full restoration IDs, merge behavior, preference restoration, and secret exclusions.
- [x] Ensure failed or cancelled operations never trigger success notifications or destructive-completion haptics.
- [x] Test expected failures without throwing synthetic exceptions and verify that unexpected programming errors are not silently reduced to normal operation failures.

### Task 12: Standardize Bloc state consumption across feature screens

**Files:**
- Modify: `lib/features/vacancy/presentation/cubit/vacancy_cubit.dart`
- Modify: `lib/features/vacancy/presentation/screens/vacancy_screen.dart`
- Modify: `lib/features/practice/presentation/cubit/practice_cubit.dart`
- Modify: `lib/features/practice/presentation/screens/practice_screen.dart`
- Modify: `lib/features/search/presentation/screens/search_screen.dart`
- Modify: `lib/features/ai_settings/presentation/screens/ai_settings_screen.dart`
- Modify: `lib/features/backup/presentation/screens/data_settings_screen.dart`
- Modify: `lib/features/chat_history/presentation/screens/chat_history_screen.dart`
- Modify: `lib/features/chat/presentation/screens/chat_screen.dart`
- Modify: `lib/features/settings/presentation/screens/settings_screen.dart`
- Modify: `lib/features/catalog/presentation/screens/edit_topic_screen.dart`
- Modify: `lib/features/home/presentation/screens/home_screen.dart`
- Modify: `lib/features/training/presentation/screens/topic_screen.dart`
- Modify: `lib/app/app.dart`
- Modify: affected additional Cubits and widgets identified in Task 1
- Modify: `test/ui/vacancy_screen_test.dart`
- Migrate: `test/ui/vacancy_view_model_test.dart` → `test/features/vacancy/vacancy_cubit_test.dart` for Cubit-level coverage
- Migrate: `test/ui/chat_view_model_test.dart` → appropriate existing or new Chat Cubit test files according to covered behavior
- Modify: `test/ui/chat_screen_test.dart`
- Modify: `test/ui/chat_history_screen_test.dart`
- Modify: `test/ui/practice_discuss_test.dart`
- Modify: `test/ui/settings_screen_test.dart`
- Modify: `test/visual_test.dart`

- [x] Establish the standard screen convention: immutable Bloc state for rendering, Cubit commands for user intents, and listeners or explicit command outcomes for one-time UI effects.
- [x] Remove redundant `phase`, `error`, `draft`, and `questions` state-forwarding getters from `VacancyCubit` after migrating their callers.
- [x] Replace the obsolete `_model` naming in `VacancyScreen` with direct Cubit access or a consistently named `_cubit` command accessor.
- [x] Render Vacancy questions, errors, topic selection, preview state, and button availability from the `VacancyState` supplied to the builder.
- [x] Avoid mixing builder-provided state with independent reads of the Cubit's current state during the same render.
- [x] Use stable local snapshots or appropriate listening mechanisms for modal content rather than repeatedly reading a potentially changed parent context.
- [x] Remove unnecessary explicit `bloc:` arguments when a matching ancestor `BlocProvider` already supplies the intended instance.
- [x] Retain explicit Bloc instances where a genuine ownership or scope distinction requires them.
- [x] Use `BlocSelector` where a widget depends on a small immutable state projection and unnecessary rebuilds are meaningful.
- [x] Retain useful computed presentation properties where they express actual derived behavior rather than duplicate a state field.
- [x] Ensure business decisions remain outside widgets while presentation-only validation, focus, scrolling, controller management, and navigation remain supported.
- [x] Keep navigation, snackbar display, haptics, and other one-time effects outside state builders.
- [x] Preserve existing user input during state changes, theme changes, language changes, validation failures, and streaming updates.
- [x] Preserve generation cancellation when AI becomes disabled and existing Vacancy preview editing and saving behavior.
- [x] Verify modal dialogs continue using the correct existing Cubit without creating duplicate instances.
- [x] Remove obsolete ViewModel terminology from affected test names, source comments, and declarations.
- [x] Verify no existing form field, command, interaction, or visual state is removed during the refactor.

### Task 13: Replace nullable chat route combinations with type-safe presentation scenarios

**Files:**
- Modify: `lib/features/chat/presentation/chat_route_content.dart`
- Modify: `lib/features/chat/domain/entities/chat_context.dart` only if a shared capability requires adjustment
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart` only where runtime parameter structure requires adjustment
- Modify: `lib/app/router.dart`
- Modify: `test/features/chat/chat_cubit_test.dart`
- Modify: `test/ui/chat_screen_test.dart`
- Modify: `test/ui/practice_discuss_test.dart`
- Create: `test/features/chat/chat_route_content_test.dart`

- [x] Replace `_ChatRouteKind` and its shared nullable payload fields with typed presentation scenarios or equivalent scenario-specific immutable widgets.
- [x] Keep scenario-specific required data non-nullable.
- [x] Represent free conversation with its optional conversation identifier.
- [x] Represent new-topic creation without unrelated topic, question, or question-number fields.
- [x] Represent topic extension with a required `InterviewTopic`.
- [x] Represent topic discussion with a required `InterviewTopic`.
- [x] Represent question discussion with a required `InterviewQuestion`, required question number, and an optional draft with an appropriate default.
- [x] Represent question editing with the required topic and question.
- [x] Remove placeholder `questionNumber = 0` assignments from unrelated scenarios.
- [x] Remove `topic!` and `question!` assertions caused by the current nullable scenario representation.
- [x] Preserve the existing public named construction API where practical to minimize router changes.
- [x] Derive the appropriate existing sealed Domain `ChatContext` from each presentation scenario without maintaining independently mutable or contradictory scenario information.
- [x] Keep localized titles, system prompts, introductions, suggestions, initial questions, and input drafts in Presentation.
- [x] Preserve the exact existing capabilities and restrictions of every chat context, including authorized AI question completion.
- [x] Use exhaustive Dart pattern matching where a sealed presentation representation is selected.
- [x] Remove file-level lint suppressions made unnecessary by the redesigned constructors.
- [x] Preserve route-scoped ChatCubit ownership and avoid recreation during ordinary theme or locale rebuilds.
- [x] Verify all six scenarios construct the expected localized content and Domain context.
- [x] Verify question numbers remain one-based in displayed titles and draft text remains unchanged across navigation.

### Task 14: Standardize GoRouter page navigation and audit unsafe null assertions

**Files:**
- Modify: `lib/features/practice/presentation/screens/practice_screen.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/features/vacancy/presentation/screens/vacancy_screen.dart`
- Modify: `lib/features/ai_settings/presentation/cubit/ai_settings_cubit.dart`
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `lib/features/chat/domain/usecases/send_chat_message.dart`
- Modify: `lib/features/chat_history/presentation/cubit/chat_history_cubit.dart`
- Modify: additional affected handwritten files identified in Task 1
- Modify: `test/ui/practice_discuss_test.dart`
- Modify: `test/ui/swipe_back_test.dart`
- Modify: `test/ui/chat_screen_test.dart`
- Modify: `test/ui/vacancy_screen_test.dart`
- Modify: `test/widget_test.dart`

- [x] Replace the PracticeScreen page-level `Navigator.of(context).pop()` with GoRouter navigation.
- [x] Verify the final-question exit behavior when practice was opened through normal navigation and when reached through a direct URL.
- [x] Preserve the existing intended destination when there is no previous page to pop.
- [x] Use `context.push`, `context.go`, `context.pop`, or the corresponding GoRouter API for GoRouter-managed application pages.
- [x] Retain `Navigator.pop` for Flutter-managed dialogs, modal sheets, Cupertino action sheets, and form result dismissal.
- [x] Verify modal dismissal uses the appropriate modal context and preserves returned values.
- [x] Audit forced null assertions in handwritten application, Domain, and Presentation code.
- [x] Replace avoidable assertions on repeatedly accessed nullable state properties with local promoted values or Dart patterns.
- [x] Replace unsafe typed-result extraction with exhaustive success and failure handling.
- [x] Simplify nullable route-extra extraction without redundant forced assertions or casts.
- [x] Preserve established route parameter validation and existing unknown-route behavior.
- [x] Retain narrowly justified framework assertions only where a documented invariant guarantees the value and a safer representation would not improve correctness.
- [x] Do not introduce fallback values that conceal invalid required business data.
- [x] Verify application back navigation, nested routes, browser URL behavior, platform back handling, swipe-back gestures, and modal return values.

### Task 15: Simplify DevmateApp and organize route composition

**Files:**
- Modify: `lib/app/app.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/app/di/injection.dart` where composition boundaries require adjustment
- Modify: `lib/features/chat/presentation/chat_route_content.dart`
- Create: `lib/app/routes/route_page.dart`
- Create: `lib/app/routes/home_routes.dart`
- Create: `lib/app/routes/chat_routes.dart`
- Create: `lib/app/routes/settings_routes.dart`
- Create: `lib/app/routes/training_routes.dart`
- Modify: `test/support/test_app.dart`
- Modify: `test/app/di/injection_test.dart`
- Modify: `test/widget_test.dart`
- Modify: `test/ui/swipe_back_test.dart`
- Modify: `test/ui/chat_screen_test.dart`
- Modify: `test/ui/practice_discuss_test.dart`
- Modify: `test/ui/settings_screen_test.dart`
- Modify: `integration_test/app_smoke_test.dart`

- [x] Keep `DevmateApp` responsible for application-level state provision, theme selection, localization, startup gating, and router hosting.
- [x] Remove obsolete repository imports, constructor parameters, and duplicate providers left after the Practice migration.
- [x] Remove redundant explicit `bloc: settings` usage where the ancestor SettingsCubit provider already establishes the intended scope.
- [x] Remove unnecessary route-level SettingsCubit providers where the application-level provider is sufficient, while preserving standalone test composition.
- [x] Extract common route-page construction and transition behavior into `route_page.dart`.
- [x] Preserve the existing platform-specific transition duration, page keys, restoration IDs, arguments, and custom transition behavior.
- [x] Group Home, Search, and Vacancy route declarations in `home_routes.dart`.
- [x] Group Chat History, free chat, topic creation, topic extension, topic discussion, and question discussion routes in `chat_routes.dart`.
- [x] Group Settings, AI Settings, and Data Settings routes in `settings_routes.dart`.
- [x] Group Topic, topic editing, question editing, and Practice routes in `training_routes.dart`.
- [x] Preserve existing nested route relationships, including question-editing Chat routes nested under Topic.
- [x] Keep `router.dart` as the central GoRouter factory responsible for global routing configuration, route assembly, and unknown-route handling.
- [x] Keep dependency resolution inside explicitly approved application composition files.
- [x] Prefer narrow typed factory callbacks or application-owned route composition helpers where they avoid exposing GetIt unnecessarily.
- [x] Do not introduce feature-to-feature Presentation imports by moving composition logic into feature implementations.
- [x] Avoid barrel exports whose sole purpose is hiding import counts or concealing dependency direction.
- [x] Preserve AI availability observation without recreating route-scoped Cubits or losing active screen state.
- [x] Preserve existing route paths, deep links, route parameters, browser URL reflection, platform back behavior, and navigation results.
- [x] Verify theme, locale, and AI availability changes reuse the existing router and active Cubit instances.
- [x] Verify startup failure recovery creates or activates only one normal application router.

### Task 16: Strengthen architecture enforcement using semantic Dart analysis

**Files:**
- Modify: `tools/check_architecture.dart`
- Modify: `test/architecture/architecture_rules_test.dart`
- Modify: `pubspec.yaml` only if an additional direct development dependency is necessary
- Modify: `pubspec.lock` only if dependencies change
- Modify: `.github/workflows/ci.yml` only if the existing architecture invocation requires adjustment
- Create: additional checker implementation files under `tools/architecture/` only where separating dependency analysis from declaration analysis improves maintainability

- [x] Retain the current deterministic architecture checker command and production source discovery behavior.
- [x] Reuse the installed `analyzer` package for Dart AST inspection and resolved declaration analysis where syntax alone is insufficient.
- [x] Replace source-text regular expressions for repository exposure, Cubit dependencies, and manual construction with declaration and expression inspection.
- [x] Resolve public field, getter, method-return, and constructor-parameter types where required to identify actual Domain repository capabilities.
- [x] Detect public repository forwarding regardless of whether a member is named `repository`, `data`, `reader`, `service`, or another arbitrary identifier.
- [x] Include narrow repository capabilities such as `CatalogReader`, `CatalogEditor`, `CatalogTransfer`, `ProgressReader`, `ProgressResetter`, and `QuestionAnswerRecorder`.
- [x] Detect repository exposure through inferred getter types and relevant type aliases.
- [x] Reject direct repository access from feature screens and widgets, including `context.read<ProgressReader>()`, `RepositoryProvider.of`, and equivalent resolved provider lookups.
- [x] Reject repository dependencies supplied through widget constructors.
- [x] Reject manual Cubit construction inside screens and widgets while permitting registered factory callbacks at approved composition boundaries.
- [x] Detect direct Cubit-to-Cubit dependencies through constructor arguments, fields, getters, and equivalent resolved references.
- [x] Preserve legitimate application-level ownership, existing-instance providers, and modal access to an already owned Cubit.
- [x] Reject direct Domain dependencies on `dart:io`, `dart:ui`, Flutter, GoRouter, project UI packages, Bloc, DI infrastructure, serialization libraries, HTTP clients, storage plugins, and platform implementation packages.
- [x] Prefer a small explicit policy for permitted Domain dependencies over an incomplete expanding blacklist of known infrastructure packages.
- [x] Preserve legitimate pure Dart dependencies used by existing Domain code.
- [x] Detect prohibited dependencies hidden behind handwritten barrel exports and transitive Core utilities.
- [x] Preserve relative import, package import, export, conditional directive, generated-file, and feature-cycle handling.
- [x] Enforce the application composition boundary for GetIt using resolved imports and references rather than matching comments or string literals.
- [x] Update the approved composition boundary to reflect the final router organization without allowing unrestricted service location throughout `lib/app/`.
- [x] Keep the distinction between architectural rules and stylistic preferences; do not mechanically prohibit every null assertion, explicit Bloc instance, or Navigator operation.
- [x] Avoid false positives from documentation comments, string literals, variable names, and unrelated classes with similar names.
- [x] Preserve useful diagnostics containing source path, line number, offending type or dependency, and violated rule.
- [x] Ensure isolated architecture fixtures have sufficient package and analysis context for semantic checks.
- [x] Fail clearly when semantic resolution required for a rule is unavailable rather than silently treating unresolved code as compliant.
- [x] Add failing fixtures reproducing the audit's accepted `dart:io`, `go_router`, and `DemoRepository get data` violations.
- [x] Add failing fixtures for renamed repository fields, inferred getters, narrow capability forwarding, direct repository provider lookup, manual Cubit construction, and Cubit-to-Cubit dependencies.
- [x] Add passing fixtures for correct Cubit constructor injection, BlocProvider-based screen composition, legal Domain dependencies, modal dismissal, and application route composition.
- [x] Verify intentionally invalid fixtures are rejected for the intended rule rather than merely failing due to unresolved imports.
- [x] Verify the final production dependency graph passes the strengthened checker.
- [x] Preserve the existing CI architecture check and keep its execution practical for local development.

### Task 17: Align documentation and complete compatibility verification

**Files:**
- Modify: `ARCHITECTURE.md`
- Modify: `CONTRIBUTING.md`
- Modify: `docs/adr/0007-feature-first-clean-architecture-and-cubit.md`
- Modify: `README.md` only where existing architecture descriptions require correction
- Modify: `test/widget_test.dart`
- Modify: `test/visual_test.dart`
- Modify: `integration_test/app_smoke_test.dart`
- Modify: affected existing regression tests and generated outputs through their corresponding generators

- [x] Document the final application startup sequence, blocking catalog failure state, explicit retry, and independent progress recovery behavior.
- [x] Document initialization barriers and the distinction between initialization and deliberate storage refresh.
- [x] Document the final ownership rules for application-scoped dependencies, authoritative repositories, and route-scoped Cubits.
- [x] Document Injectable runtime configuration, shared capability aliases, and disposal ownership.
- [x] Document the standard Bloc screen pattern using immutable state for rendering and Cubit commands for user intents.
- [x] Document when BlocBuilder, BlocSelector, BlocListener, and `context.read` are appropriate.
- [x] Document that widgets must not access repositories directly or implement business completion rules.
- [x] Document the distinction between GoRouter page navigation and Navigator-managed modal dismissal.
- [x] Document typed expected failure handling and propagation of unexpected programming errors.
- [x] Document type-safe presentation scenarios and the policy against avoidable forced null assertions and placeholder required values.
- [x] Document the final route organization and permitted application composition boundaries.
- [x] Document the strengthened architecture checker, its semantic rules, legitimate exceptions, and local validation commands.
- [x] Remove obsolete references to application-scoped CatalogCubit, TrainingCubit, legacy repository APIs, and superseded ViewModel conventions.
- [x] Ensure architecture documentation describes the actual final implementation rather than an intended future structure.
- [x] Regenerate affected Injectable, Freezed, and localization outputs.
- [x] Verify deterministic generation and the absence of obsolete generated declarations.
- [x] Execute the full offline regression suite and existing browser-specific scenario.
- [x] Verify the approved startup failure and retry behavior with controlled dependencies.
- [x] Verify compatibility with existing persisted catalog data, progress, preferences, secure settings, chat history, and version 1 backup fixtures.
- [x] Record unavailable device, browser, or platform checks separately without treating them as passed.

## Validation

### Validation after each task

Run the applicable checks after every implementation task:

```bash
dart format --output=none --set-exit-if-changed lib test tools integration_test
flutter analyze --no-pub
dart run tools/check_architecture.dart
```

Run the affected existing tests and newly added regression tests.

When Injectable or Freezed declarations change:

```bash
dart run build_runner build
```

When localization declarations change:

```bash
flutter gen-l10n
```

Every task must leave the application compilable, with compatible interfaces, updated callers, valid generated outputs, and passing applicable tests.

### Final automated validation

```bash
flutter pub get
flutter gen-l10n
dart run build_runner build

dart format --output=none --set-exit-if-changed lib test tools integration_test

flutter analyze

dart run tools/check_architecture.dart

flutter test --coverage $(find test -name '*_test.dart' ! -path 'test/manual/*')
```

Run the existing Web keyboard scenario separately:

```bash
flutter test --platform chrome test/ui/chat_screen_test.dart \
  --plain-name 'web Enter sends and Shift+Enter keeps a multiline draft'
```

Repeat code generation and verify that no additional generated content is produced.

Do not run metered AI tests under `test/manual/` without explicit authorization.

Use `testAppWidgets` and the existing application test harness for tests that create the application router and dependency container. Preserve cleanup inside the widget-test callback rather than relying on teardown after the virtual clock has stopped.

If the offline suite exceeds the existing documented five-minute investigation threshold, identify the stalled tests using the expanded reporter instead of increasing timeouts.

### Startup and data safety validation

Verify through controlled datasource and application tests:

- A successful initial catalog load permits normal startup.
- An absent user catalog record is handled as a legitimate empty user catalog.
- A failed initial catalog read displays the blocking error screen.
- Failure while reading user topics, extra questions, or overrides never publishes a partially initialized catalog.
- A failed catalog initialization does not start progress initialization.
- A failed catalog initialization does not permit mutations, replacement, reset, or backup creation against incomplete data.
- Existing storage remains unchanged after unsuccessful initialization.
- The Retry action starts a new initialization attempt without duplicating the dependency container.
- Repeated Retry taps do not start concurrent initialization operations.
- A successful retry restores normal startup with the existing user data.
- A failed refresh preserves the last successfully published snapshot.
- Saved language and theme settings are respected on the startup error screen.
- A requested deep link remains available after successful recovery.
- Telegram host readiness and router attachment are not duplicated.
- Initial progress loading performs one storage read when bootstrap and Home request the same initialization.
- Explicit progress retry after failure performs a new read.
- Deliberate storage refresh remains available where required.

### Architectural validation

Verify automatically that:

- Domain has no Flutter, UI framework, routing, DI, network-client, serialization, or platform implementation dependencies.
- Feature modules access other features exclusively through public Domain contracts.
- The feature dependency graph remains acyclic.
- Core does not depend on feature implementations.
- Screens and widgets do not directly consume repository capabilities.
- Cubits do not expose repositories through public members.
- Cubits do not depend on other Cubits.
- Screens do not manually construct Cubits.
- Application pages obtain route-scoped Cubits through BlocProvider.
- GetIt is used only at approved composition boundaries.
- All production application-owned repositories resolve through Injectable-generated registrations.
- Narrow repository capability aliases resolve to the same authoritative instances.
- Separate route-scoped Cubit resolutions produce independent instances.
- Application and test teardown release owned resources exactly once.
- No obsolete CatalogCubit, TrainingCubit, associated state declarations, or legacy public catalog operations remain.
- The strengthened architecture checker rejects deliberately invalid fixtures, including the violations missed by the previous checker.

### Practice and presentation validation

Verify through Cubit and widget tests:

- Practice displays the correct initial XP value.
- Practice reacts to shared progress updates without directly consuming repositories in the screen.
- AI discussion completes only the relevant question when the existing maximum-score condition is satisfied.
- Returning from an unsuccessful or incomplete AI discussion preserves the current practice stage.
- An unrelated progress update does not complete the current question.
- Failed answer persistence never advances practice.
- Repeated assessment cannot reduce a previously achieved score.
- A 5 XP result can improve to 10 XP.
- Advancing to the next question preserves the existing input and scrolling behavior.
- Finishing the final question exits through the intended GoRouter navigation path.
- Vacancy generation, cancellation, draft preview editing, topic selection, question removal, and saving remain functional.
- Disabling AI during generation cancels the existing operation.
- Theme and locale changes do not discard active form input or recreate route-scoped Cubits.
- Modal forms, dialogs, and action sheets continue returning their expected values.
- Existing narrow and wide layouts remain visually consistent.

### Typed failure validation

Verify through controlled expected and unexpected failure scenarios:

- Recoverable storage, validation, network, configuration, and partial-operation failures use typed outcomes.
- Expected failures are not converted into artificial programming exceptions.
- Non-nullable successful values are not replaced with ambiguous null or false error indicators where callers require a typed distinction.
- Unexpected programming errors remain observable and preserve useful stack traces.
- Expected Chat provider failures remain distinguishable from history persistence failures.
- A disposed-session programming error cannot be reported as a successful send.
- Cancellation and interruption remain distinct from unexpected programming errors.
- Pending messages are persisted before sending where required.
- Retry does not duplicate pending user messages.
- Final message persistence and interrupted-message recovery remain correct.
- Backup validation failure remains distinguishable from potentially partial restoration.
- A failed operation never triggers a success notification or destructive-completion haptic.
- Credentials, request headers, raw provider responses, and sensitive sentinel strings never enter user-visible failures.

### Chat route validation

Verify every supported scenario:

- Free conversation.
- New-topic creation.
- Topic extension.
- Topic discussion.
- Question discussion.
- Question editing.

For each scenario, verify its localized title, required presentation data, system prompt, suggestions, initial input, and Domain capabilities.

Ensure that:

- No unrelated placeholder question numbers are required.
- Required topics and questions are non-nullable in their applicable scenarios.
- Question titles retain the existing one-based numbering.
- Draft input is preserved.
- AI completion is available only in the authorized question-discussion context.
- Existing chat URLs, history identifiers, and deep links remain compatible.

### Manual UI and integration validation

Use the existing application smoke test on an available dedicated test device or emulator:

```bash
flutter test integration_test/app_smoke_test.dart -d <device-id>
```

The existing integration smoke test clears application preferences. Do not run it against a user installation containing data that must be preserved.

Manually verify where supported:

- Launch with existing persisted application data without clearing storage.
- Startup failure and successful retry using controlled failing storage dependencies.
- Home loading, progress summaries, retry, and new-topic creation.
- Topic editing, question creation, modification, and deletion.
- Practice assessment, comparison, rewrite, AI discussion, and completion.
- Search results and navigation.
- Language and theme changes while a feature screen is active.
- AI disable and re-enable behavior.
- Chat creation, history loading, streaming, retry, cancellation, and conversation deletion.
- Long streaming messages, scrolling, and input preservation.
- Vacancy generation and saving into new and existing topics.
- Backup export, merge, replacement, and partial failure handling.
- Existing deep links, browser navigation, swipe-back gestures, and platform back handling.
- Modal dialogs, bottom sheets, and Cupertino action sheets.
- Telegram host theme precedence, initialization, and navigation.
- Existing light and dark appearance across narrow and wide layouts.

### Platform build verification

On hosts with the corresponding SDKs available:

```bash
flutter build web
flutter build apk --debug
flutter build macos --debug
flutter build ios --simulator
flutter build windows
```

Keep existing platform configuration and SPM integration unchanged.

Windows-specific verification requires a Windows host. Record unavailable checks separately and do not classify them as successful.

## Acceptance Criteria

- Failed initial catalog loading cannot silently discard or overwrite persisted user data.
- The application displays a localized blocking startup error screen with an explicit Retry action when catalog initialization fails.
- Successful retry resumes startup without duplicated dependencies, router instances, or host initialization.
- Progress initialization is deduplicated and never normalizes scores against an unsuccessfully initialized catalog.
- Practice business completion rules and progress observation are owned by Domain and PracticeCubit rather than PracticeScreen.
- No feature screen or widget directly receives or reads repository capabilities.
- Obsolete CatalogCubit, TrainingCubit, associated states, and legacy public catalog operations are removed.
- Production catalog and progress repositories are registered through Injectable and share authoritative instances across all consumers.
- Expected recoverable failures use consistent typed outcomes without artificial exception-based control flow.
- Unexpected programming errors are not silently converted into successful operations or ordinary recoverable failures.
- Feature screens render immutable Bloc state and invoke Cubits through explicit user-intent commands.
- Redundant state-forwarding getters and obsolete ViewModel conventions are removed from the migrated presentation paths.
- Chat presentation scenarios cannot represent invalid combinations of required topics, questions, or question numbers.
- GoRouter manages application page navigation while Flutter Navigator remains available for legitimate modal dismissal.
- Application composition and route declarations are organized without weakening feature isolation or introducing unnecessary abstractions.
- The architecture checker rejects the previously undetected Domain dependency and repository exposure violations.
- Existing persisted data, backup compatibility, navigation, AI capabilities, localization, and visual behavior are preserved.
- Static analysis, formatting, deterministic generation checks, architecture checks, and all available non-manual automated tests pass.
- Architecture documentation accurately describes the implemented dependency graph, ownership rules, failure policy, and development conventions.

## Execution Notes

### Task 1 verification baseline (2026-12-16, commit 513931a)

- `dart format --output=none --set-exit-if-changed lib test tools integration_test`: 223 files, 0 changed.
- `flutter analyze --no-pub`: no issues.
- `dart run tools/check_architecture.dart`: verified (143 production Dart files).
- Non-manual suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')`: 410 passed, 1 skipped. Matches the audit baseline exactly; no pre-existing failures.

### Task 2 verification (2026-12-16)

Implementation:

- `CatalogReader` now exposes a `CatalogInitialization` enum (`unread`, `failed`, `loaded`) and documents `loadSnapshot()` as the explicit typed load/retry operation; in-memory repositories (no `UserTopicsDataSource`) are `loaded` from construction, preserving their behavior.
- `CatalogRepositoryImpl` tracks the state inside the existing serialized mutation queue (`_initialization` only mutated by enqueued entries), so loads, retries, refreshes, and mutations are deterministically ordered and overlapping initializations serialize into consistent snapshots without nested queue waits (`mergeImport` stays outside the queue and checks the barrier before scheduling its per-topic mutations).
- Barrier sites: `addUserTopic`, `addQuestionsToTopic`, `updateQuestion`, `deleteQuestion`, `updateTopicMeta`, `reset`, `replaceWithImport`, `restoreSnapshot`, `mergeImport` (reject before any scheduled mutation), and the synchronous `exportSnapshot` (so backup export cannot silently produce a built-in-only snapshot; `BackupCoordinator` maps the rejection to `operationFailed` via its existing `on Exception` catches). Legacy throwing operations surface a private `_CatalogNotInitializedException`; `_capture` maps it to `StorageFailure.unavailable('catalog not initialized')`. `app_failure.dart` needed no change.
- `loadSnapshot()` reads topics, extras, and overrides into definite-assignment temporaries and publishes only after all reads succeed; a failed initial read sets `failed` (`StorageFailure.read` for inaccessible storage, `ValidationFailure.malformed` for undecodable/wrongly-shaped documents), while a failed refresh after a successful load keeps the published snapshot and stays `loaded`. Retry = calling `loadSnapshot()` again.
- `LocalUserTopicsDataSource` now distinguishes absent records (`null` → empty), inaccessible storage (exception propagates), and undecodable/wrongly-shaped documents (`FormatException`) while keeping tolerant skipping of individually invalid entries; DTO parsing, entry-level tolerance, and storage keys are untouched.

Fixture updates (persistent-backed repositories now load before mutating, preserving each test's original intent): `topic_catalog_test.dart` (4 sites), `catalog_cubit_test.dart`, `home_cubit_test.dart` (also completed `_FailingUserTopics` with real `loadExtra`/`loadOverrides`/`saveExtra`/`saveOverrides` implementations instead of a throwing `noSuchMethod`, which initialization now legitimately exercises), `chat_view_model_test.dart` (5 sites), `backup_repository_impl_test.dart` (3 `failingCatalog` sites). `catalog_contracts_test.dart` gained an in-memory-initialization contract test.

New coverage: `test/features/catalog/catalog_initialization_test.dart` (12 tests) — delayed initialization with queued mutations, read failure at each storage stage, corrupted documents per stage, failed initialization → queued mutation rejections → successful retry, failed refresh preserving the previous snapshot, storage untouched after unsuccessful initialization, overlapping initializations, uninitialized rejection of mutations/transfers/resets/export (legacy and typed), in-memory behavior, and real-datasource distinctions (absent vs corrupt vs tolerant entries) via `InMemorySharedPreferencesAsync`.

Validation: `dart format --output=none --set-exit-if-changed` 224 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (143 files); offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 423 passed, 1 skipped (baseline 410+1; +13 new tests, no pre-existing failures).

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run; the Chrome keyboard scenario is unaffected by this task and was not run. The startup-level blocking error screen and progress-initialization gating are Task 3/Task 4 scope; `bootstrap.dart` still calls the legacy `catalog.load()` wrapper until Task 7 removes it.

### Task 3 verification (2026-12-16)

Implementation:

- `lib/app/startup/startup_state.dart`: sealed `StartupState` with `StartupInitializing`, `StartupFailed`, and `StartupReady(router)` (manual sealed classes, no codegen; the ready state carries the single `GoRouter`).
- `lib/app/startup/startup_cubit.dart`: composition-owned `StartupCubit` observing the typed `loadSnapshot()` result. One public `initialize()` serves both the first attempt (awaited inside `bootstrap()` before `runApp`, so the first frame is either the router or the error screen) and every explicit retry. Progress `load()` starts with `unawaited` only after catalog success (Home keeps its own progress loading/error experience; Task 4 deduplicates initialization). On readiness the cubit creates and attaches the single router exactly once (`state is StartupReady` + `_initializing` guards suppress duplicate and post-ready requests). `close()` disposes the created router exactly once, so container reset teardown stays deterministic for failed, retried, and successful startups.
- `lib/app/app.dart`: `DevmateApp` now takes the `startup` cubit (plus unchanged `environment`, `settings`, `progress`, `locale`) and gates on a `BlocBuilder<StartupCubit, StartupState>`: ready → `MaterialApp.router`, failed → blocking localized `StartupErrorScreen`, initializing → minimal spinner (unseen on normal startup because the first attempt completes before the first frame). A `GoRouter get router` switch getter preserves the existing `app.router` call sites (`widget_test.dart`, `chat_screen_test.dart`, `swipe_back_test.dart`, `settings_screen_test.dart` read it for navigation; it throws a `StateError` before readiness).
- `lib/app/bootstrap.dart`: keeps `configureDependencies()`, `settings.load()` before catalog language selection, and the manual repository registrations (Task 8 scope); no longer calls `catalog.load()` or creates/attaches the router itself. Registers the startup cubit in the container with a dispose hook; retry never repeats registration.
- `lib/main.dart`: unchanged — `bootstrap()` still completes the first initialization attempt before `runApp`, and `environment.ready()` still fires exactly once after the first usable rendered frame, including a startup failure frame.
- `lib/l10n/app_en.arb` + `app_ru.arb`: added `startupErrorTitle`/`startupErrorMessage` ("Couldn't start Devmate" / "Application data couldn't be loaded. Your saved data is unchanged." and Russian equivalents); the Retry action reuses the existing `retry` key. Generated files refreshed with `flutter gen-l10n`.
- `lib/app/startup/startup_error_screen.dart`: blocking screen built from existing design-system components (`DevMateSpacing`, palette `error` color, `FilledButton`, `Eyebrow`-style typography) with the app theme and saved locale. No raw exception messages or storage details are rendered; the Retry button disables while initialization is in progress and the cubit suppresses duplicate requests.
- `test/support/test_dependencies.dart`: registers a container-owned startup cubit (composition parity with bootstrap). `test/support/test_app.dart`: awaits `startup.initialize()` before pumping, passes the cubit to `DevmateApp`, and drops the explicit router disposal (container reset closes the cubit, which disposes the router).
- `integration_test/app_smoke_test.dart`: teardown is now `await getIt.reset()` only (cubit dispose releases the router exactly once); `app.progress` usage unchanged.
- `test/app/di/injection_test.dart`: added a test container ownership test (startup initializes to ready against an in-memory catalog; reset closes the cubit).

New coverage (13 tests):

- `test/app/startup/startup_cubit_test.dart` (8): catalog-before-progress ordering via a shared event log, failed startup blocking progress and router creation, retry reusing the same dependencies with exactly one router, repeated failures then success, duplicate-request suppression during an in-flight attempt, no re-initialization after readiness, progress-load failure not blocking readiness, and deterministic close for failed startups (GoRouter cannot be subclassed in go_router 18, so router disposal is verified by use-after-dispose `FlutterError` on `routeInformationProvider`).
- `test/app/startup/startup_error_screen_test.dart` (4): the real-harness flow with a controlled failing datasource — blocking error screen replaces all routes (Home never constructed), progress load count stays 0 until the retry, no raw storage/exception text, retry resumes startup at a deep link requested while blocked (`defaultRouteNameTestValue = '/search'`, set after the first pump because the framework's placeholder `MaterialApp(home:)` intentionally lets the engine route name override `initialRoute` and logs a benign "Could not navigate to initial route" notice when a deep link is pending; the log is debug-only and cannot bypass the error state) — plus saved Russian language and light theme surviving on the error screen, disabled retry while an in-flight attempt is gated, and retry rerunning through the same failing catalog.

Validation: `dart format --output=none --set-exit-if-changed` 229 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (146 production Dart files); offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 436 passed, 1 skipped (Task 2 baseline 423+1; +13 new tests, no pre-existing failures); Chrome keyboard scenario `flutter test --platform chrome test/ui/chat_screen_test.dart --plain-name 'web Enter sends and Shift+Enter keeps a multiline draft'` passed.

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run; its teardown was updated for the new router ownership but not executed. `lib/app/di/injection.config.dart` needed no regeneration (no Injectable/Freezed declarations changed; the startup cubit is manually composed). The blocked-state framework notice described above is a debug-log artifact of the placeholder navigator, not a user-visible failure.

### Task 4 verification (2026-12-16)

Implementation:

- `ProgressReader` now exposes `ensureInitialized()` alongside a documented `load()`: `load()` is the deliberate fresh-storage reload (backup creation, `importQuestions(replace: true)`, `restoreBackup`, `resetProgress`/`resetAll` leads, and the AI `get_progress` tool keep calling it unchanged; `BackupCoordinator` and `chat_tools.dart` needed no code change beyond a clarifying comment), while `ensureInitialized()` is the idempotent one-time initialization: it shares a single in-flight read between simultaneous callers, short-circuits on the already-loaded repository without rereading storage, and clears its in-flight state on failure so an explicit retry (startup Retry, Home retry) performs a new read.
- `ProgressRepositoryImpl`: the shared read body moved to a private `_readStorage()` enqueued through the existing `_enqueueWrite` queue, so initialization serializes with answer recording, resets, restores, and merges, and persistence-before-publication is untouched; normalization still runs against the same `CatalogReader.knownIds`. The in-flight future is wrapped with `whenComplete` (clears `_initialization` on every completion) and `.ignore()`d so a fire-and-forget caller (startup) cannot turn a deliberately-observed progress failure into an unhandled zone error, while awaiting callers still receive unexpected programming errors (StateError propagates; only `Exception` is mapped to `StorageFailure.read()`).
- `StartupCubit` fires `unawaited(_progress.ensureInitialized())` after catalog success; `HomeCubit.loadProgress()` now calls `ensureInitialized()` instead of `load()`, so bootstrap/startup and Home share one initial storage read (previously two) and a failed Home retry re-reads. `TrainingCubit.load()` (still referenced by tests until Task 6) delegates to `ensureInitialized()`. `bootstrap.dart` and `router.dart` needed no change (Home still triggers `loadProgress()` from its route builder; the dedup happens at the repository).
- `FakeProgressRepository` mirrors the contract: separate `_initialized` flag for init dedup (the in-memory fake starts mutation-ready as before), a `loadCalls` counter on both the fake and `FakeProgressDatasource`, and `ensureInitialized()` that reads once and short-circuits after success.

Test changes:

- `startup_cubit_test.dart`: `_ControlledProgress` implements `ensureInitialized()` (same event log and call counting; all 8 existing assertions unchanged).
- `startup_error_screen_test.dart`: dropped the now-redundant `_CountingProgress` subclass (the base fake counts reads itself); its three construction sites use `FakeProgressRepository()` with unchanged assertions (`loadCalls` 0 while blocked, 1 after successful retry).
- New repository coverage in `training_cubit_test.dart` (5 tests): simultaneous initialization requests share exactly one storage read; successful initialization is reused without rereading while a deliberate `load()` does reread and republish; failed initialization clears its in-flight state so a retry reads again; a failed deliberate refresh keeps the previously published durable snapshot (no destructive recovery to empty/partial data); initialization and a queued `recordAnswer` share the serialized queue.
- New consumer coverage: `home_cubit_test.dart` proves `loadProgress()` reuses initialization without a second storage read (`loadCalls` stays 1); `backup_repository_impl_test.dart` proves `createBackup` deliberately reloads storage after initialization (`loadCalls` 1 → 2 with refreshed scores in the second backup); `chat_tools_test.dart` proves `get_progress` rereads storage after initialization (fresh `reviewed`/`completed` counts).
- Existing XP-limit, improvement, duplicate-action, deleted-question, merge, and ordering tests pass unchanged.

Validation: `dart format --output=none --set-exit-if-changed` 229 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (146 production Dart files); offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 444 passed, 1 skipped (Task 3 baseline 436+1; +8 new tests, no pre-existing failures).

Diagnosis note: the first suite run failed `test/app/di/injection_test.dart` (startup fires the read fire-and-forget against a real `LocalProgressDatasource` whose `SharedPreferencesAsyncPlatform` is unset, so the read throws `StateError`). A `git stash` comparison proved the failure was introduced by this task, not pre-existing: the old `load()` path was silently absorbed by `_enqueueWrite`'s internal error-handling listener, while the new `whenComplete` wrapper had no listener on its rethrown error. Fixed with `.ignore()` on the shared in-flight future (errors still propagate to awaiting callers); the failing test and the full suite then passed.

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run; the Chrome keyboard scenario was not run (chat platform behavior is untouched; chat logic is covered by the offline chat suite). Manual startup/data-safety scenarios are covered indirectly by the controlled-datasource tests above, not by device runs.

### Task 5 verification (2026-12-16)

Implementation:

- `TrainingProgress.isMastered(question)` now encapsulates the maximum-score completion rule (`knownAnswerScore`) in Training Domain; the widget no longer compares `scoreFor(...) != 10`.
- `PracticeCubit` takes `ProgressReader` alongside the existing `QuestionAnswerRecorder` (Injectable runtime params `topic`/`initialIndex` preserved; `injection.config.dart` and `practice_state.freezed.dart` regenerated via `dart run build_runner build`). It seeds `PracticeState.points` from the authoritative snapshot at construction, subscribes to `updates`, mirrors each published snapshot into the XP projection only (stage, index, saving, and assessment outcome untouched; emit guarded by `isClosed`), and cancels the subscription in `close()`. `advance()` now preserves `points` (a fresh state would have reset the displayed XP after advancing).
- `completeFromChat(question)` replaces the unconditional command: completion requires (a) the discussed question still to be the active one (id match against the current index, so a stale return after advancing is ignored) and (b) the authoritative snapshot to satisfy the Domain `isMastered` rule. It returns whether the session completed so the screen keeps its scroll-to-top effect. Progress updates never complete questions; only this explicit chat-return command does, so updates for unrelated questions cannot complete the active question.
- `PracticeScreen` no longer imports repositories: the `context.read<ProgressReader>` getter, the `StreamBuilder<TrainingProgress>` XP widget, and the numeric threshold are gone; XP renders through `BlocSelector<PracticeCubit, PracticeState, int>`; `_discussWithAi` captures the discussed question before pushing the chat route and calls the validating cubit command; navigation, text controllers, focus, and scrolling stay in the screen.
- Composition: the practice-route and application-level `RepositoryProvider<ProgressReader>` are removed (verified `PracticeScreen` was the only production widget consuming the provider; remaining consumers are Cubits/use cases injected through constructor DI), the obsolete `DevmateApp.progress` parameter/field is removed, bootstrap and `test/support/test_app.dart` no longer pass progress to `DevmateApp`, and the integration smoke test resolves `getIt<ProgressReader>()` from the composition boundary instead of `app.progress`.
- Tests: every direct `PracticeCubit` constructor call updated (`practice_cubit_test.dart`, `practice_discuss_test.dart`, `visual_test.dart`); `TrainingCubit` dependencies removed from practice/visual scenarios (the shared-store test asserts against the repository itself). New cubit coverage: initial XP from the authoritative snapshot, mirrored shared updates (including an unrelated question's update moving only XP), subscription cancellation on close (listener-counting double), chat completion rules (non-mastered discussion does not complete, 5→10 improvement completes, unrelated and stale questions ignored). New widget coverage: returning from a non-completing AI discussion keeps the comparison stage with no success panel, and chat completion renders the success panel plus '10 XP' from Bloc state. Existing state sequences gained the intermediate XP-only emission (both the real repository and the fake publish `updates` synchronously during a successful record).

Validation: `dart format --output=none --set-exit-if-changed` 229 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (146 production Dart files); offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 450 passed, 1 skipped (Task 4 baseline 444+1; +6 new tests, no pre-existing failures).

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run (its progress resolution was updated in this task); the Chrome keyboard scenario was not run (chat platform behavior untouched; the offline chat suite passed). The behavioral verification items are covered by the new cubit/widget tests above, not by device runs.

### Task 6 verification (2026-12-16)

Implementation:

- Deleted the six obsolete production files: `catalog_cubit.dart`, `catalog_state.dart` (+ freezed), `training_cubit.dart`, `training_state.dart` (+ freezed); the `TrainingError` enum and its five presentation error kinds went with `training_state.dart`. No production consumer existed outside these files (Task 5 had already removed the practice/visual/`DevmateApp`/router references); `injection.config.dart` never referenced them, so regeneration produced no diff.
- New `test/features/catalog/catalog_repository_impl_test.dart` (2 tests) migrates the unique coverage from `catalog_cubit_test.dart`: applied mutations (`createTopic`/`removeQuestion`/`editTopic`, typed APIs already) notify `updates` observers and stay visible in the snapshot; a failed write surfaces as an unexpected programming error (`Error`, not `Exception`, so typed `_capture` rethrows `StateError`), keeps the previous snapshot, fires no update, and keeps `initialization == loaded`. Dropped as redundant elsewhere: cubit-state alignment (obsolete forwarding), load-from-storage (`topic_catalog_test.dart` 'load restores topics from the JSON store'), failed-write snapshot preservation (`topic_catalog_test.dart` 'failed writes do not change the visible catalog'), unmodifiable snapshot (`catalog_contracts_test.dart`).
- New `test/features/training/progress_repository_impl_test.dart` (24 tests) migrates all valuable `training_cubit_test.dart` coverage to repository-level calls (`ensureInitialized`/`load`, `recordAnswer`, `resetTopicProgress`, `resetProgress`, `restoreProgress`): XP no-farming + persistence, queued record behind initial load (success and failure → `unavailable`), failed load blocking destructive writes until retry, duplicate in-flight rejection, reset/save queue interleavings (3 tests), concurrent resets, per-topic reset across reload, deleted-question pruning and orphan rejection (`questionDeleted` typed failure), failed save keeping published progress, restore replace/merge/drops-deleted/failure, typed load failure vs preserved programming errors, and Task 4's five `ensureInitialized` tests unchanged. Presentation-only assertions (`TrainingError` kinds, `loading`/`saving` flags) were dropped; their product meaning stays covered by `practice_cubit_test.dart` (saving state sequences) and `home_cubit_test.dart` (progress retry).
- The 'catalog has 10 topics x 12 questions with unique ids and answers' shape test moved to `test/data/topic_catalog_test.dart` as 'built-in catalog has 10 topics x 12 questions with unique ids' — its only available home; this file was added to the Task 6 list above as a small necessary dependency (preserves product coverage; `questionCatalog` was already imported there).
- `home_cubit_test.dart`, `topic_cubit_test.dart`, `practice_cubit_test.dart`, `practice_discuss_test.dart`, `visual_test.dart` needed no change: Task 5 had already removed their `TrainingCubit` dependencies, and a fresh grep confirmed zero remaining production/test/docs-code references to the deleted declarations (only historical plan documents mention them, as records).

Validation: `dart format --output=none --set-exit-if-changed` 223 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (142 production Dart files, -4 for the deleted files); offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 448 passed, 1 skipped (Task 5 baseline 450+1; -29 obsolete tests, +27 migrated/kept tests, no pre-existing failures); `dart run build_runner build` rerun twice — first run wrote 1 output (no-op injection config), second wrote 0 outputs, and the deleted freezed files were not recreated.

Migration fix note: the first suite run failed 3 migrated tests I had authored wrong, not product regressions: (1) the catalog `updates` subscription was installed before `loadSnapshot()`, whose initial publication also notifies (subscription moved after load); (2) the failed-mutation test used a typed-result assertion where a `StateError`-throwing datasource propagates the `Error` (now `expectLater(..., throwsStateError)`, matching the original coverage); (3) the record-during-reset test expected 5 points where `knewAnswer: true` yields 10. All three fixed and the full suite passed.

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run (it never referenced the deleted Cubits); the Chrome keyboard scenario was not run (chat platform behavior untouched; the offline chat suite passed). Task 7 will still remove the legacy exception-based catalog operations the migrated tests deliberately continue to use as fixture conveniences (`catalog.deleteQuestion` in three progress tests), per that task's own file list.

### Task 7 verification (2026-12-16)

Implementation:

- `CatalogRepository` remains solely the aggregate contract combining `CatalogReader`, `CatalogEditor`, and `CatalogTransfer` for application composition (bootstrap registers one authoritative instance; `external_module.dart` still exposes the narrow capability aliases from it); its legacy declarations (`load`, `addUserTopic`, `addQuestionsToTopic`, `updateQuestion`, `deleteQuestion`, `updateTopicMeta`, `reset`) are deleted, so `CatalogReader.loadSnapshot()` is the only catalog-loading operation and every mutation/transit path is typed.
- `CatalogRepositoryImpl` now declares only `implements CatalogRepository` (the aggregate already implies the narrow contracts). The former public legacy methods became private implementation cores named after their typed entry points (`_createTopic`, `_appendQuestions`, `_editQuestion`, `_removeQuestion`, `_editTopic`, `_reset`); each typed method is `_capture(<core>)` and `mergeImport` awaits `_createTopic`/`_appendQuestions` directly, so a per-topic failure still aborts the merge with its typed failure and nothing after it is attempted (same propagation as before). `mergeImport` stays outside the mutation queue and only awaits enqueued entries, so no nested queue waits exist; replacement/reset operations remain single enqueued entries.
- Expected validation is now explicit: missing topic/question throws a dedicated `_CatalogEntityNotFoundException` (mapped by `_capture` to the same `ValidationFailure.malformed` as before), and `on ArgumentError` — a programming-error type — is no longer caught as validation control flow. `_CatalogNotInitializedException` → `StorageFailure.unavailable`, `FormatException` → malformed, other `Exception` → `StorageFailure.write`, and `StateError`/`Error` programming failures keep propagating through `_capture` unchanged. Serialized mutation ordering, `nextUniqueTitle` conflict handling, UUID generation, overrides, extra questions, and multi-document partial-persistence reporting are untouched (the bodies moved verbatim).
- No production caller referenced the legacy API anymore (Task 3 removed the bootstrap `catalog.load()`; Task 6 removed the last Cubit consumer), so `bootstrap.dart`, `startup_cubit.dart`, and `external_module.dart` needed no code change; no Injectable/Freezed declarations changed, so `injection.config.dart` needed no regeneration.
- Test fixtures migrated to the typed API with explicit unwrapping or existing success/failure conventions: `topic_catalog_test.dart` (all ~40 call sites; a `_load` helper asserts `loadSnapshot()` success for every fixture load; used topics unwrap `.valueOrNull!`; discarded-result mutations assert `isSuccess`; failed-write assertions keep `throwsStateError` on the typed methods since `StateError` propagates `_capture`; the parallel-creation test asserts `everyElement(isA<Success<InterviewTopic>>())`; two test descriptions renamed to the typed names), `catalog_initialization_test.dart` (the uninitialized-rejection test now asserts the typed `createTopic` storage-unavailable failure instead of legacy throws), `edit_topic_cubit_test.dart`, `home_cubit_test.dart`, `search_cubit_test.dart`, `topic_cubit_test.dart` (incl. `resetCatalog()`), `progress_repository_impl_test.dart` (3 `removeQuestion` fixtures), `injection_test.dart` (DI fixture via `createTopic`; disposal test still expects `throwsStateError`, now through `createTopic`), `widget_test.dart`, `settings_screen_test.dart` (7 seeding sites), `edit_topic_screen_test.dart` (`_BrokenCatalog` overrides typed `editTopic`/`editQuestion` returning `StorageFailure.write()` — the same typed outcome `_capture` previously produced from the thrown `Exception`), `topic_screen_test.dart`, `vacancy_view_model_test.dart`, `chat_view_model_test.dart` (5 fixture loads assert `loadSnapshot()` success), and `backup_repository_impl_test.dart` (3 `failingCatalog` loads).

Verification: `dart format --output=none --set-exit-if-changed` 223 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (142 production Dart files); offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 448 passed, 1 skipped, exactly the Task 6 baseline (no new tests needed: the migrated fixtures keep every existing behavioral assertion, and missing-entity validation stays covered by `catalog_contracts_test.dart` and `edit_topic_cubit_test.dart` expecting `ValidationFailure`).

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run (it never referenced the legacy catalog API); the Chrome keyboard scenario was not run (chat platform behavior untouched). The two remaining `updateQuestion` names in Presentation are `VacancyCubit`'s own draft-preview command, unrelated to the removed catalog repository contract.

### Task 8 verification (2026-12-16)

Implementation:

- `ExternalModule` now owns the production repository composition: `catalogRepository(UserTopicsDataSource, CatalogLanguageSelection)` and `progressRepository(ProgressLocalDatasource, CatalogReader)` module factories annotated `@Environment(Environment.prod)` + `@LazySingleton(dispose: …)` register `CatalogRepositoryImpl`/`ProgressRepositoryImpl` against their aggregate Domain interfaces as prod-only lazy singletons. Top-level `disposeCatalogRepository`/`disposeProgressRepository` functions (aggregate-typed with an `is` check, following injectable's `FutureOr dispose(T)` signature rule) are referenced exactly once by the owning registrations; the six narrow capability aliases stay dispose-free, so container reset disposes each repository once. The repository impl files needed no changes (annotations live in application composition, keeping feature Data free of DI types).
- New application-owned runtime configuration `CatalogLanguageSelection` (plain mutable holder of built-in `InterviewTopic` lists, declared in `external_module.dart`, prod lazy singleton). `bootstrap()` still computes `settings.state.language.locale?.languageCode ?? platformDispatcher.locale.languageCode` after `settings.load()` (Flutter locale resolution stays in composition) and assigns it before `getIt<CatalogRepository>()`/`getIt<ProgressRepository>()` are first resolved. Because the registrations are lazy (`gh.lazySingleton`, not eager `gh.singleton`), nothing constructs the catalog during `configureDependencies()`, so saved settings are always available first. `StartupCubit` keeps receiving the aggregates typed as `CatalogReader`/`ProgressReader`, so `startup_cubit.dart` needed no change.
- The progress factory consumes `CatalogReader` — the same alias every other consumer resolves — so progress normalizes against the one authoritative catalog instance. The `flutter_secure_storage` ignore exception, prod-only platform registrations (`AppEnvironment`, `FlutterSecureStorage`, `ChatHistoryRepository`), and test-specific manual registrations in `createTestDependencies` are preserved; `createTestDependencies`/`test_app.dart` needed no change because the generated test environment excludes the prod-only repositories and keeps its explicit overrides.
- Removed the two obsolete `ignoreUnregisteredTypesInPackages` entries for the catalog/progress contract files from `injection.dart` (the generated registrations now resolve the `ExternalModule` alias dependencies); only `flutter_secure_storage` remains. `bootstrap.dart` lost its `CatalogRepositoryImpl`/`ProgressRepositoryImpl` constructions and both manual `registerSingleton` calls (grep-verified: the only remaining manual registration is the Task-3-owned `StartupCubit`).
- Generated `injection.config.dart` regenerated with `dart run build_runner build`; rerun writes 0 outputs (deterministic).
- `test/app/di/injection_test.dart` (4 → 7 tests): the prod configuration test additionally asserts `CatalogLanguageSelection`/`CatalogRepository`/`ProgressRepository` registration; a new prod-graph test proves lazy deferral (a language assigned only after `configureDependencies()` is the one the catalog is built with — `composeCatalog` requires a non-empty question list for a base topic to be visible), identity of all six capability aliases with the aggregates, and container-owned disposal exactly once (after `reset()` catalog mutations throw `StateError`, progress reset fails typed); a new test-environment test proves production repositories and the runtime selection are absent from `Environment.test` so test overrides stay separate; the isolated-container test now asserts `ProgressReader`/`QuestionAnswerRecorder` identity, and duplicate `HomeCubit`/`PracticeCubit` resolutions are non-identical while the capability aliases they share resolve to the same authoritative repositories.

Generator discovery: `@lazySingleton(dispose: …)` (lowercase const variable with arguments) is invalid Dart — the analyzer reports `creation_with_non_type` and the AOT/lean builder only surfaces `Could not resolve annotation for …`. The working form is `@LazySingleton(dispose: …)` (class constructor); the codebase's existing argument-bearing annotations (`@Singleton(dispose: …)`) already used the class form.

Validation: `dart format --output=none --set-exit-if-changed` 223 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (142 production Dart files); `dart run build_runner build` deterministic (second run wrote 0 outputs); `flutter test test/app/di/injection_test.dart` 7 passed; `flutter test test/app/` 19 passed; offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 450 passed, 1 skipped (Task 7 baseline 448+1; +2 new DI tests, no pre-existing failures).

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run (it calls the unchanged `bootstrap()` signature); the Chrome keyboard scenario was not run (chat and platform behavior untouched). Dispose ordering between the two repositories is covered structurally (reverse-registration order, independent queues) rather than by a dedicated ordering test; both dispose bodies are unchanged from Task 2/Task 4 implementations already covered by the disposal tests.

### Task 9 verification (2026-12-16)

Implementation:

- Consumption convention: the established `if (result case Failure<T>(:final failure))` short-circuit (already used by `InitializeChatSession`, `ChatCubit`, `VacancyCubit`, `BackupCoordinator`) plus destructuring `switch` over the sealed `Result` is now applied consistently across the three migrated areas; `test/core/result_test.dart` documents the convention with pattern-matching regression tests. `result.dart` itself needed no change (no shared operations were genuinely missing), nor did `app_failure.dart`/`failure_localization.dart` (all needed failure codes and localizations already exist).
- AI Settings: `AiSettingsCubit.load()` returns `Result<AiSettingsValues>` (previously `AiSettingsValues?` with `throw settingsResult.failureOrNull!` + broad `catch (_)`) and `save()` returns `Result<void>` (previously `bool` via the same throw/catch pattern); both now propagate programming errors. The overlapping-save guard returns `CancellationFailure` (the `HomeCubit`/`BackupCubit` convention). The nullable `AiSettingsOperationError?` state signal is deleted from `AiSettingsState` (nothing in production read it; the typed command result is the single failure channel) and `ai_settings_state.freezed.dart` was regenerated (rerun writes 0 outputs). `AiSettingsScreen` consumes the typed outcomes in `_load`/`_save` and lost its broad `catch (_)` blocks in `_load`, `_save`, and `_testSearch`; the localized `settingsLoadError`/`settingsSaveError` messages are unchanged and the ephemeral `AiSettingsValues` mechanism, provider selection, credential handling, and connection testing are untouched (credentials still only flow through the ephemeral return value, never through emitted state).
- Chat History: `ChatHistoryCubit.create()` returns `Result<ChatSummary>` (failed creation is a typed `Failure` that resets `busy`; a `CancellationFailure` distinguishes an overlapping-creation guard rejection; `busy` stays set on success until `finishCreation()`); `removeIfEmpty()` returns `Result<bool>` where `Success(false)` is the intentionally kept non-empty conversation and a `Failure` reports check/deletion trouble; `load()`/`delete()` consume the typed results via pattern matching with the broad `catch (_)` blocks removed. `readError`/`writeError` remain as presentation flags, now derived exclusively from typed results. The screen consumes the typed outcomes, drops its `catch (_)` blocks, and keeps the `finally { finishCreation() }` cleanup; the empty-conversation auto-create flow, retry, and deletion behavior are unchanged. `chat_history_state.dart` needed no change.
- Settings: all 8 `catch (_)` sites in `PreferencesRepositoryImpl` became `on Exception`, so expected storage trouble still maps to typed `StorageFailure` results (with the existing optimistic-snapshot and independent-load fallback behavior preserved verbatim) while unexpected programming errors now propagate; `LlmSettingsRepository` and `ChatHistoryRepository` already used `on Exception` and needed no changes. `SettingsCubit` needed no code change: it keeps the optimistic immediate application, independently loaded preferences with fallbacks, void commands, and explicit typed persistence failures reported by the repository (logged, not converted to exceptions/booleans); `settings_screen.dart` and the localization files needed no change.
- New regression coverage (12 tests): `ai_settings_cubit_test.dart` (+2) — overlapping save rejected as typed `CancellationFailure` while the first attempt completes, and `StateError` from the repository stays observable as a thrown error on load and save; `settings_cubit_test.dart` (+3) — optimistic theme survives a failed infrastructure write while the repository keeps reporting the typed `StorageFailure`, `StateError` from the datasource propagates through `changeTheme` with the optimistic choice kept, and datasource reads map to typed failures while programming errors propagate; `chat_history_cubit_test.dart` (+3) — failed read reported as `readError` without an empty-list success, failed creation is a typed `Failure<ChatSummary>` that resets `busy`, overlapping creation rejected as `CancellationFailure`, and `StateError` from `list()`/`create()` stays observable with `finishCreation()` cleanup; `chat_history_screen_test.dart` (+1) — a failed creation shows the localized write-error notice and never navigates to the conversation route; `result_test.dart` (+3) — the pattern-matching consumption convention (if-case short-circuit, destructuring switch, is-checks).

Migration note: `_FailingThemeDatasource.writeThemeCode` in `settings_cubit_test.dart` now throws an `Exception` instead of `StateError` — under the new convention `StateError` models a programming error that must propagate, so the export-rollback test simulates its expected storage failure with an `Exception` and a separate `_BrokenThemeDatasource` fixture proves propagation.

Validation: `dart run build_runner build` deterministic (second run wrote 0 outputs); `dart format --output=none --set-exit-if-changed` 223 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (142 production Dart files); affected suites — `result_test.dart` + `ai_settings_cubit_test.dart` + `settings_cubit_test.dart` + `chat_history_cubit_test.dart` 40 passed, `chat_history_screen_test.dart` 4 passed, `settings_screen_test.dart` 32 passed; offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 462 passed, 1 skipped (Task 8 baseline 450+1; +12 new tests, no pre-existing failures). Localization declarations did not change, so `flutter gen-l10n` was not required.

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run; the Chrome keyboard scenario was not run (chat streaming failure semantics are Task 10 scope; chat platform behavior untouched). The settings screen intentionally keeps its existing no-visual-feedback persistence-failure behavior (documented in the screen's class doc); surfacing it would be a product change outside this task. The failed-creation widget test covers the notice-and-stay behavior; recovery from a later successful retry is covered at the cubit level.

### Task 12 verification (2026-12-16)

- Removed VacancyCubit forwarding getters and migrated VacancyScreen rendering to the immutable builder state; renamed `_model` to `_cubit`, stabilized the action-sheet state snapshot, and kept all operations as Cubit commands. ChatScreen now renders its phase, readiness, message, draft, and update projections from the `ChatState` supplied to its builder. Removed redundant explicit Bloc arguments from provider-backed feature builders and the app SettingsCubit builder.
- Migrated Vacancy and Chat workflow tests out of `test/ui/*view_model_test.dart` into feature-oriented test paths and updated Vacancy assertions to inspect `state` directly.
- Validation: `dart format --output=none --set-exit-if-changed lib test tools integration_test` passed; `flutter analyze --no-pub` passed; `dart run tools/check_architecture.dart` verified 142 Dart files; affected Vacancy, Chat, practice, history, and settings suites passed (104 passed, 1 skipped).
- Limitations: no device/manual UI run was performed.

### Task 11 verification (2026-12-16)

- Removed the artificial reset `StateError` and UI catches that converted expected backup command failures or unexpected programming errors into ordinary failure notices. `DataSettingsScreen` now branches on typed `Result` values for import, restore, reset, and reset-all; platform adapter catches are limited to `Exception` for file selection/sharing.
- `BackupCubit._run` now returns repository typed outcomes directly, keeps the operation guard/state lifecycle, and lets unexpected errors propagate while `finally` restores idle state.
- Restore failure classification now reports `partialRestore` only for storage-write failures after mutation sequencing began. Validation, cancellation, unavailable/read failures remain their original typed failure rather than being mislabeled partial. Sequential multi-store writes and conservative storage-write partial reporting remain unchanged.
- Added a BackupCubit regression test proving an unexpected `StateError` propagates and operation state is reset. Existing settings UI backup tests cover failed reset haptics, restore partial notices, import/merge, IDs, preferences, and secret exclusions.

Validation: `dart format --output=none --set-exit-if-changed lib test tools integration_test` passed (224 files, 0 changed); `flutter analyze --no-pub` passed; `dart run tools/check_architecture.dart` verified (142 Dart files); affected suites `flutter test test/features/backup/backup_cubit_test.dart test/features/backup/backup_repository_impl_test.dart test/data/data_transfer_test.dart test/ui/settings_screen_test.dart` passed (63 tests).

Limitations: no separate `data_settings_screen_test.dart` was needed because existing `settings_screen_test.dart` covers these outcomes. No device/manual backup scenario was run.

### Task 10 verification (2026-12-16)

Implementation:

- Session contract (`chat_session.dart`): new typed `ChatStreamFailure extends NetworkFailure` (code `networkRequestFailed`, no payload — user-facing detail stays in the message snapshot) documents the four-way distinction: expected provider failures arrive as this typed failure after `ChatSessionFailed` + failed snapshot; interrupted generation is event-based and never a failure; persistence trouble flows through typed `Result`s; every other thrown object is a programming error that must propagate. `ChatSessionPort.send` documentation updated accordingly.
- Data adaptation: `OpenAiCompatibleProvider.sendMessageStream` now surfaces genuine provider failures as stream errors (`fail()` adds the error to the bridge before closing), gated on the same condition that marks the message (`_active && !abort.isCompleted`), so consumer cancellation and dispose-mid-stream stay error-free (both cancel tests unchanged and passing). This exposed and fixed a pre-existing classification bug: the `onDone` empty-reply marking overwrote the `fail()`-marked error kind when a failing SDK stream closed normally (401 responses arrived as `emptyReply`, not `keyRejected`); onDone now marks `emptyReply` only when the reply is not already failed. `ProviderChatSession.send` adapts raw provider stream errors into `ChatStreamFailure` with `Error.throwWithStackTrace` (original stack preserved); session-misuse `StateError`s (disposed/overlapping/invalid retry) still propagate raw.
- `SendChatMessage`: the unconditional `catch (_)` is gone. Only `on ChatStreamFailure` is caught; anything else propagates with its original stack trace. The provider failure is returned as the typed operation result even when chat history is absent (previously an unconditional `voidSuccess`). An additional snapshot check (after the stream ends, before interrupted replacement, skipped when interrupted) catches failures represented only by a marked snapshot (e.g. empty replies) so they cannot become successful sends either. Persistence trouble keeps priority over reporting the provider failure; pending persistence, retry dedup, final persistence, `saveInterruptedIfPending` replacement, and interruption timing (`isInterrupted` is evaluated after the stream ends, preserving close-during-reply semantics) are unchanged.
- `ChatCubit.send`: `persistenceError` is now `result.failureOrNull is StorageFailure`, so `ChatStreamFailure` results never trigger the history-save-error notice; unexpected session programming errors clear `streaming` via `_emit` before rethrowing with `Error.throwWithStackTrace` (previously the state stayed `streaming: true` on such a crash); `_replyInFlight` reset stays in `finally`. `chat_state.dart`, `chat_screen.dart`, and `initialize_chat_session.dart` needed no change (the screen's `persistenceError`-driven notice and the typed initialization path were already correct under the new contract).
- Vacancy: `GenerateVacancyQuestions` catches only `on ChatStreamFailure` (the broad `on Exception` is removed — programming errors propagate to `VacancyCubit.generate`, which already rethrows with cleanup) and keeps the failed-snapshot check; `VacancyCubit` needed no change.
- `TestSessionAdapter` mirrors the production adaptation, so legacy notifier-backed fakes behave like real sessions.
- New/updated regression coverage (16 new tests): `test/features/chat/send_chat_message_test.dart` (10: provider failure with/without history, snapshot-only failure, pending write failure preventing the send, persistence-failure priority, interrupted replacement, retry dedup, disposed/overlapping misuse propagation, unexpected error propagating with a sentinel stack trace object); `chat_cubit_test.dart` (+2: provider failure never sets persistenceError and persists the failed turn; unexpected session error clears streaming, keeps persistenceError false, and propagates); `provider_chat_session_test.dart` (the provider-stream-throw test now asserts `throwsA(isA<ChatStreamFailure>())`); `llm_chat_provider_cancel_test.dart` (+1: real-server 401 failure surfaces the raw `AuthenticationException` from `sendMessageStream` and marks the answer `keyRejected`); `llm_chat_provider_test.dart` (3 tests updated to expect the failing stream error while keeping marking/retry/context-exclusion assertions); `chat_view_model_test.dart` (+1: raw non-Exception provider stream error is adapted as a provider failure; the stream-failure test now asserts `persistenceError` is false); `vacancy_view_model_test.dart` (+1: provider stream failure yields `VacancyGenerationFailure`/`VacancyFailure.generation` with busy state released); `chat_screen_test.dart` (+1: provider failure renders the localized key-rejected message, never the raw diagnostic string, never the history-save notice, no exception).

Validation: `dart format --output=none --set-exit-if-changed` 224 files, 0 changed; `flutter analyze --no-pub` no issues; `dart run tools/check_architecture.dart` verified (142 production Dart files); affected suites (`send_chat_message_test`, `chat_cubit_test`, `provider_chat_session_test`, `llm_chat_provider_test`, `llm_chat_provider_cancel_test`, `llm_tool_loop_test`, `chat_view_model_test`, `vacancy_view_model_test`, `chat_screen_test`) all passed; offline suite `flutter test $(find test -name '*_test.dart' ! -path 'test/manual/*')` — 478 passed, 1 skipped (Task 9 baseline 462+1; +16 new tests, no pre-existing failures); Chrome keyboard scenario `flutter test --platform chrome test/ui/chat_screen_test.dart --plain-name 'web Enter sends and Shift+Enter keeps a multiline draft'` passed. No Injectable or Freezed declarations changed, so `build_runner`/`gen-l10n` were not required.

Limitations: `integration_test/app_smoke_test.dart` requires a device/emulator and was not run (it exercises unchanged bootstrap/launch paths). Real-network send failures are covered by the loopback-HTTP 401 test and the unreachable-endpoint tests; no test asserts behavior against a live provider.

### Obsolete Cubit inventory (Task 6 targets)

Production declarations exist but have zero production consumers outside their own files:

- `lib/features/catalog/presentation/cubit/catalog_cubit.dart` + `catalog_state.dart` (+ generated): `CatalogState` carries only `topics`; no error enum.
- `lib/features/training/presentation/cubit/training_cubit.dart` + `training_state.dart` (+ generated): includes `enum TrainingError { progressLoad, progressUnavailable, duplicateAction, questionDeleted, answerSave }`; `TrainingCubit.recordAnswer` is `@Deprecated('Use QuestionAnswerRecorder.recordAnswer instead.')`.

Test-only consumers that must migrate in Task 6:

- `test/features/catalog/catalog_cubit_test.dart` (4 `CatalogCubit` constructions; persistence/mutation-ordering coverage moves to `catalog_repository_impl_test.dart`).
- `test/features/training/training_cubit_test.dart` (20 tests; `TrainingError` asserted at lines 258/328; local datasource doubles `DelayedProgressDatasource`, `PausedLoadDatasource`, `ErroringLoadDatasource`, `PausedResetDatasource` extend `FakeProgressDatasource`; initialization/concurrency/duplicate-action/XP coverage moves to `progress_repository_impl_test.dart`).
- `test/features/practice/practice_cubit_test.dart:152-153` constructs `TrainingCubit(repo)` and calls `training.load()` only to seed progress — replace with direct repository seeding.
- `test/ui/practice_discuss_test.dart:23,130-131` takes an optional `TrainingCubit` parameter.
- `test/visual_test.dart:59-60,78-79` constructs `TrainingCubit(progress)` + `model.load()` and provides `RepositoryProvider<ProgressReader>`.

### Legacy catalog API consumers (Task 7 targets)

`CatalogRepository` still exposes legacy exception-based `load()`, `addUserTopic`, `addQuestionsToTopic`, `updateQuestion`, `deleteQuestion`, `updateTopicMeta`, `reset()` next to the typed `CatalogReader` (`topics`, `snapshot`, `updates`, `topicById`, `hasTitle`, `knownQuestionIds`, `loadSnapshot`), `CatalogEditor` (`createTopic`, `appendQuestions`, `editQuestion`, `removeQuestion`, `editTopic`), and `CatalogTransfer` (`exportSnapshot`, `replaceWithImport`, `restoreSnapshot`, `mergeImport`, `resetCatalog`).

Production legacy callers:

- `lib/app/bootstrap.dart:52` `await catalog.load()` — discards the `loadSnapshot()` result; startup proceeds on a base-topics-only snapshot after a storage failure.
- `lib/features/catalog/presentation/cubit/catalog_cubit.dart:32` `_repository.load()` (obsolete Cubit itself).
- `lib/features/catalog/data/repositories/catalog_repository_impl.dart` — legacy methods are the shared implementation core; typed methods wrap them (`_capture(() => addUserTopic(...))` etc.). `mergeImport` calls `addUserTopic`/`addQuestionsToTopic` directly; it is not itself enqueued, so no deadlock today. `resetCatalog() => _capture(reset)`.

Production typed callers (keep on narrow contracts): `EditTopicCubit` (`CatalogEditor` + `CatalogReader`), `HomeCubit` (`CatalogReader` + `CatalogEditor.createTopic`), `VacancyCubit` (`CatalogEditor.createTopic`/`appendQuestions` + `CatalogReader`), `ApplyChatDraft` (`CatalogEditor`), `BackupCoordinator` (`CatalogTransfer`), `SearchCubit`, `TopicCubit`, `ChatCubit`, `ChatSessionFactory`/`InitializeChatSession`/`chat_tools` (`CatalogReader`), `ProgressRepositoryImpl` (`CatalogReader.knownQuestionIds`).

Test legacy callers (update fixtures in Task 7): `test/data/topic_catalog_test.dart` (~40 calls incl. `reset()` and `expectLater(..., throwsStateError)`), `catalog_cubit_test.dart`, `widget_test.dart` (`repository.load()` + `addUserTopic`), `test/app/di/injection_test.dart:101` (DI alias-identity fixture via `addUserTopic`) and `:138` (disposal test expecting `throwsStateError` from legacy `addUserTopic`), `test/ui/settings_screen_test.dart` (7 `addUserTopic` + `model.load()` fixtures), `test/ui/edit_topic_screen_test.dart:25,66` (+ fake implementing legacy `updateTopicMeta`/`updateQuestion` at 387,396), `test/ui/topic_screen_test.dart`, `test/ui/vacancy_view_model_test.dart:249`, `test/features/catalog/edit_topic_cubit_test.dart`, `test/features/home/home_cubit_test.dart:14,24`, `test/features/training/topic_cubit_test.dart` (incl. `catalog.reset()` at 73), `test/features/search/search_cubit_test.dart`, `test/features/training/training_cubit_test.dart` (`catalog.deleteQuestion`).

### Progress capability inventory (Tasks 4-5 targets)

Contracts in `lib/features/training/domain/repositories/progress_repository.dart`: `ProgressReader` (`progress`, `updates`, `Future<Result<void>> load()` — already typed), `QuestionAnswerRecorder` (`recordAnswer`), `ProgressResetter` (`resetTopicProgress`), aggregate `ProgressRepository` (`resetProgress`, `restoreProgress`). Sole production implementation: `ProgressRepositoryImpl` (owning `_enqueueWrite` serialization, `_loaded` gate via `_requireLoaded()`, persistence-before-publish, catalog normalization through `CatalogReader.knownQuestionIds`). Datasource: `ProgressLocalDatasource` + `LocalProgressDatasource`. Failure entity: `ProgressFailure` (domain/entities/progress_failure.dart).

Test doubles: `test/support/fake_progress_repository.dart` (`FakeProgressRepository implements ProgressRepository`, `FakeProgressDatasource implements ProgressLocalDatasource`); `training_cubit_test.dart` datasource doubles listed above.

Narrow capability consumers:

- `ProgressReader`: `HomeCubit`, `TopicCubit`, `ChatCubit`, `PracticeScreen` (`context.read<ProgressReader>()` — violation), `DevmateApp` (ctor + `RepositoryProvider.value` — to remove), `router.dart` (container lookup + practice-route `RepositoryProvider.value` — to remove), `chat_tools.dart`, `InitializeChatSession`, `ChatSessionFactory`.
- `QuestionAnswerRecorder`: `PracticeCubit`, `ChatCubit`, `chat_tools.dart`, `InitializeChatSession`, `ChatSessionFactory`.
- `ProgressResetter`: `TopicCubit`.
- Aggregate `ProgressRepository`: `BackupCoordinator` (field `progress`), `bootstrap.dart` (manual `registerSingleton`), obsolete `TrainingCubit`, `DevmateApp` test harness wiring, DI aliases in `external_module.dart` (`catalogReader`, `progressReader`, `answerRecorder`, `progressResetter` forward to the aggregate singleton).

### Initialization, queues, and refresh trace (Tasks 2-4 targets)

Startup: `bootstrap()` → `configureDependencies()` → `settings.load()` → catalog language selection → manual `CatalogRepositoryImpl(...)` + `registerSingleton<CatalogRepository>` → manual `ProgressRepositoryImpl(catalogRepository: catalog)` + `registerSingleton<ProgressRepository>` → `await catalog.load()` (result discarded) → `unawaited(progress.load())` → `createRouter(getIt)` → `DevmateApp(..., progress: getIt<ProgressReader>())`. `main()` adds a post-frame `environment.ready()`.

Catalog queue: `_enqueueMutation` serializes all mutations and `loadSnapshot` itself; persistence-before-publish via temporaries already exists for reads, but a read failure only returns `Failure(StorageFailure.read())` — with `_userList` left empty there is no distinction between unread, failed, and legitimately empty, and `reset()` would then `save([])` over persisted user data (the data-loss window Task 2 closes). `_capture` maps `ArgumentError`/`FormatException` → `ValidationFailure.malformed`, other `Exception` → `StorageFailure.write()`.

Progress: `_enqueueWrite` serializes `load()` and mutations; `_requireLoaded()` makes mutations fail with `ProgressFailure.unavailable()` until a load succeeds; bootstrap and `HomeCubit.loadProgress()` both call `load()` → duplicated storage reads (Task 4 deduplicates via an idempotent `ensureInitialized()`-style capability).

Deliberate refresh reads that must survive Task 4 (fresh storage reads are required semantics): `BackupCoordinator.createBackup` (`progress.load()` before export), `importQuestions(replace:true)` (`progress.load()` before reset), `restoreBackup` (lead `progress.load()`), `resetProgress`/`resetAll` (lead `progress.load()`), `chat_tools.dart` `get_progress` tool (`repository.load()` fresh read, response format unchanged), plus `HomeCubit.loadProgress()` acting as the non-blocking Home retry path that stays separate from the new blocking startup error.

Home retry today: `home_screen.dart:168-189` shows `progressLoadFailed` retry wired to `HomeCubit.loadProgress()`; `loadProgress` guards overlapping calls via `_loadingProgress` + `state.progressLoading` and returns `CancellationFailure`.

### Widget-layer repository access (Tasks 5, 14, 16 targets)

Only one widget reads a repository: `practice_screen.dart:34` `ProgressReader get _progress => context.read<ProgressReader>()`; it also evaluates the completion rule `scoreFor(question) != 10` (line 80), calls `_cubit.completeFromChat()` unconditionally after chat, renders XP from `StreamBuilder<TrainingProgress>` over `_progress.updates` (lines 137-141), and closes the GoRouter page via `Navigator.of(context).pop()` (line 93). Providers to remove: `DevmateApp` `RepositoryProvider<ProgressReader>.value` (app.dart:33) and the practice-route one (router.dart:262); plus `DevmateApp.progress` constructor field. No other screens, dialogs, or widgets touch repositories; `GetIt` is used only in `bootstrap.dart` and `router.dart`.

### Presentation pattern inventory (Task 12 targets)

State-forwarding getters: `VacancyCubit.phase/.error/.draft/.questions` (lines 45-48); `PracticeCubit.topic/.question/.hasNext` (partial derivation over `_topic` + `state.index`); `ChatCubit.sessionReady/.appendTopicTitle/.retryPrompt`; `BackupCubit.isWorking`.

Explicit `bloc:` arguments (candidates for removal where an ancestor `BlocProvider` exists): app.dart:41 (`bloc: settings` under `BlocProvider.value`), router.dart:39 (`_aiAware` selector receives the instance), vacancy_screen.dart:153, ai_settings_screen.dart:223, search_screen.dart:44, chat_history_screen.dart:161, practice_screen.dart:156, data_settings_screen.dart:521. Route-level `BlocProvider.value(value: settings)` for `/settings` is the app-level instance re-provided; standalone tests re-create it.

ViewModel terminology: `VacancyScreen` uses `VacancyCubit get _model => context.read<VacancyCubit>()` and mixes `_model.state.*` reads with builder state; `ai_settings_screen.dart` and `llm_settings_repository.dart` retain `_model`-era comments/naming; tests `test/ui/chat_view_model_test.dart` and `test/ui/vacancy_view_model_test.dart` carry the obsolete name (Task 12 migrates them).

### Expected-failure handling inventory (Tasks 9-11 targets)

- AI Settings: `ai_settings_cubit.dart` `load()`/`save()` throw typed failures (`throw settingsResult.failureOrNull!`) then broad-`catch (_)` into `AiSettingsOperationError` enum + nullable `AiSettingsValues?`/`bool`; screen catches at 72/157/213 around connection testing and platform adapters.
- Chat: `send_chat_message.dart:50` unconditional `catch (_)` around `session.send` (the audit's swallowed-errors site); `provider_chat_session.dart:62` `catch (_)`; `chat_cubit.dart:135` `catch (error, stackTrace)` classifying send outcomes; `chat_screen.dart:712` screen-level `catch (error)`; `llm_chat_provider.dart:143,299` provider error adaptation; `chat_tools.dart:349` tool-loop catch.
- Chat History: `chat_history_cubit.dart:37,56` broad catches reducing results to `readError`/`writeError` booleans; `create()` returns `null` on failure and rethrows from the catch.
- Backup: `data_settings_screen.dart` has 8 broad `catch (_)` sites (244, 279, 315, 326, 381, 438, 468, 509) driving UI control flow; `BackupCoordinator` returns typed results with `on Exception` fallbacks distinguishing `partialRestore` via `mutationStarted`; `transfer_file_writer_io.dart:29` broad platform catch.
- Settings: `preferences_repository_impl.dart` has 8 broad `catch (_)` sites (36-144) mapping storage exceptions to typed results with fallback defaults (fallback behavior to preserve per Task 9).
- Vacancy: `vacancy_cubit.dart:173` `catch (error, stackTrace)` around generation (cancellation must stay distinct from failure).
- Data-layer typed adaptation (legitimate, keep): `catalog_payloads.dart`, `user_topics_local_datasource.dart` (`on FormatException` tolerant-entry handling to preserve), `progress_local_datasource.dart:54`, `topic_draft_parser.dart`, `backup_codec_impl.dart`, `chat_history_repository.dart` (`_MissingConversationException` sentinel), `data_transfer.dart:148`.

### Navigation inventory (Tasks 14-15 targets)

GoRouter page navigation: `context.push` for all page opens (home, search, settings/ai, settings/data, vacancy, topic, edit, practice, chat/free, chat/free/:id, chat/create, chat/create/:topicId, chat/topic/:topicId, settings/ai from chat and vacancy); `context.go('/')` in NotFoundScreen and chat_screen:166; `context.pop()` for page back in `settings_scaffold.dart:17` (with `context.go(fallback)` when it cannot pop), `vacancy_screen.dart:121`, `chat_history_screen.dart:49`; `telegram_bridge_web.dart:72` `router.pop()` for platform back. The single page-level violation is `practice_screen.dart:93` `Navigator.of(context).pop()` (final-question exit).

Legitimate `Navigator.pop` (modal only, keep): backup mode/confirm dialogs returning `_BackupMode`/`includeChats`, `platform_ui.dart` dialogs/sheets (true/false/option returns), `edit_topic_screen.dart` delete-confirm and unsaved-changes pops, `new_topic_form.dart` returning the created topic, chat message action sheet (copy/share), vacancy topic-picker sheet and question-edit dialog returning `(prompt, answer)`.

### Route inventory (Tasks 3, 15 targets)

Paths: `/` (Home), `/vacancy`, `/search`, `/settings` with nested `ai` and `data`, `/chat/free` with nested `:chatId` (optional path param), `/chat/create/:topicId` (topic extension), `/chat/create` (new-topic chat), `/chat/topic/:topicId` (discussion), `/chat/question/:topicId/:index` (0-based path index; displayed one-based `index + 1`; draft passed via `state.extra is String`), `/topic/:topicId` with nested `edit`, `edit/question/:questionId`, `practice/:index` (clamped to topic length). All pages use `_transitionPage` (platform duration, `state.pageKey`, restorationId, path+query arguments). `GoRouter.optionURLReflectsImperativeAPIs = true`; deep links resolve through `catalog.topicById` with `NotFoundScreen` fallback; unknown routes hit `errorBuilder`. Router owns presentation composition and service-locates every Cubit plus `SettingsCubit`, `CatalogReader`, `ProgressReader` from the container passed by bootstrap/test harness.

Test harness ownership: `test/support/test_app.dart` (`testAppWidgets`) creates `TestAppHarness` with real `createRouter(dependencies)` + `DevMateApp` wiring over `createTestDependencies` overrides, disposes router and resets the container inside the widget callback's `finally` (never `addTearDown` — fake-clock constraint); used by `widget_test.dart`, `chat_screen_test.dart`, `swipe_back_test.dart`, `settings_screen_test.dart`. `integration_test/app_smoke_test.dart` calls real `bootstrap()` and disposes via `app.router.dispose()` + `getIt.reset()` in addTearDown. Startup ownership changes (Task 3) must keep both harnesses compiling: they construct `DevmateApp(router:, environment:, settings:, progress:, locale:)` directly.

### Test protection map for subsequent tasks

- Catalog persistence/mutations/import/merge/reset: `test/data/topic_catalog_test.dart` (23 tests), `catalog_codec_test.dart`, `catalog_contracts_test.dart`, `data_transfer_test.dart`.
- Progress persistence/concurrency/XP/duplicate-action/merge/deleted-question: `training_cubit_test.dart` (20, to migrate), `merge_scores_test.dart`, `progress_local_datasource_test.dart`, `topic_cubit_test.dart`.
- Practice rules: `practice_cubit_test.dart`, `select_next_question_test.dart`, `test/ui/practice_discuss_test.dart`, `test/visual_test.dart`.
- Home: `home_cubit_test.dart`, `new_topic_form_test.dart`.
- Backup: `backup_repository_impl_test.dart` (12), `backup_cubit_test.dart`, `test/ui/settings_screen_test.dart` (data-settings coverage lives here today; Task 11 may add `data_settings_screen_test.dart`).
- Chat: `chat_cubit_test.dart`, `provider_chat_session_test.dart`, `llm_chat_provider_test.dart`, `llm_chat_provider_cancel_test.dart`, `chat_tools_test.dart`, `llm_tool_loop_test.dart`, `test/ui/chat_screen_test.dart` (21 incl. the Chrome keyboard test), `chat_view_model_test.dart` (23, to migrate).
- Vacancy: `vacancy_view_model_test.dart` (7, to migrate), `vacancy_screen_test.dart`.
- Settings/AI Settings: `settings_cubit_test.dart`, `ai_settings_cubit_test.dart`, `llm_settings_test.dart`, `build_defaults_test.dart`, `app_preferences_test.dart`, `test/ui/settings_screen_test.dart` (31).
- Chat history: `chat_history_cubit_test.dart`, `chat_history_access_impl_test.dart`, `chat_history_repository_test.dart`, `test/ui/chat_history_screen_test.dart`.
- Composition/DI: `injection_test.dart` (alias identity + test overrides). Cross-cutting: `architecture_rules_test.dart`, `immutable_snapshots_test.dart`, `result_test.dart`, `platform_ui_test.dart`, `reply_preview_test.dart`, `design_system_test.dart`, `edit_topic_screen_test.dart`, `topic_screen_test.dart`, `swipe_back_test.dart`, `widget_test.dart`, `integration_test/app_smoke_test.dart`.

### Independently-compilable task sequencing (Task 1 item 13)

Interfaces must change together with their consumers; the inventory above fixes the blast radius for each subsequent task: changing `CatalogRepository`/`load()` (Tasks 2, 7) touches bootstrap, obsolete `CatalogCubit`, impl internals, and the listed fixture tests; changing `ProgressReader.load()`/initialization (Task 4) touches bootstrap, `HomeCubit`, `BackupCoordinator`, `chat_tools`, `FakeProgressRepository`, and `training_cubit_test`; moving practice progress ownership (Task 5) touches `PracticeCubit` ctor call sites in `practice_cubit_test.dart`, `practice_discuss_test.dart`, `visual_test.dart`, `test_app.dart`, `injection_test.dart`, and generated `injection.config.dart` (regenerate via `dart run build_runner build` after any Injectable/Freezed change); removing obsolete Cubits (Task 6) deletes the five migration targets above in the same commit as their test migrations; startup ownership (Task 3) must update both `test_app.dart` and `integration_test/app_smoke_test.dart` in the same change. No contradicting prerequisite was found; no Scope deviations were necessary.

### Task 14 verification

- Practice final-question exit now uses GoRouter: pop to the originating topic when a page exists, otherwise navigate to the topic URL. Added coverage for both pushed navigation and direct-URL entry.
- Kept `Navigator.pop` for Flutter-managed modals/forms. Replaced redundant assertions in Vacancy state handling, route extras, chat send result extraction, and backup restoration result/payload handling with local promotions or typed pattern matching. Route path parameters and `_transitionPage`'s `ModalRoute` assertion remain tied to GoRouter/framework invariants; existing unknown-route behavior is unchanged.
- Validation passed: focused practice/navigation suites (`practice_discuss_test.dart`, `swipe_back_test.dart`, `chat_screen_test.dart`, `vacancy_screen_test.dart`, `widget_test.dart`); `dart format --output=none --set-exit-if-changed lib test tools integration_test`; `flutter analyze --no-pub`; `dart run tools/check_architecture.dart` (142 Dart files); `git diff --check`.
- Limitations: no device or manual browser URL/platform-back run was performed. Automated coverage exercised direct URL vs pushed practice entry, GoRouter swipe-back, and modal flows.


### Task 15 verification

- Simplified `DevmateApp`'s application state ownership by removing the obsolete progress/repository plumbing (already removed during Practice migration) and retaining its startup gate, theme, locale, settings, and single router hosting. Extracted shared route-page transitions into `lib/app/routes/route_page.dart`; organized route declarations into Home/Search/Vacancy, Chat, Settings, and Training route modules while keeping global GoRouter setup and unknown-route handling in `router.dart`. Factory callbacks keep GetIt resolution at the router composition boundary; no feature-to-feature Presentation imports or barrels were added.
- Settings provider inspection: the provider and explicit Bloc instance at the GoRouter boundary were retained because tests showed GoRouter route pages do not inherit `DevmateApp`'s SettingsCubit provider in this setup. The Settings route provider likewise remains necessary for SettingsScreen. These are not redundant providers; they preserve standalone route/test composition and AI availability observation.
- Validation: `dart format --output=none --set-exit-if-changed lib test tools integration_test` passed; `flutter analyze --no-pub` passed; `dart run tools/check_architecture.dart` verified 147 Dart files; `git diff --check` passed; focused composition/navigation/UI suite (`flutter test test/app/di/injection_test.dart test/widget_test.dart test/ui/swipe_back_test.dart test/ui/chat_screen_test.dart test/ui/practice_discuss_test.dart test/ui/settings_screen_test.dart`) passed (78 tests). The first focused run demonstrated the Settings provider scope requirement; after restoring explicit router-scope provision and Bloc selection, the rerun passed.
- Limitations: device integration smoke test and manual browser/platform navigation checks were not run; existing route and navigation regression tests passed.

### Task 17 verification

- Updated `ARCHITECTURE.md`, `CONTRIBUTING.md`, ADR-0007, and the README architecture summary to describe the implemented startup gate and retry, catalog initialization barrier versus deliberate reloads, independent progress recovery, Injectable ownership/aliases/disposal, Bloc rendering and command conventions, typed failure policy, GoRouter/modal navigation split, type-safe chat scenarios, route modules, and semantic architecture checker/local commands. Checked current source (`StartupCubit`, repository contracts/implementations, DI module/config, feature screens, chat route scenarios, router modules, and checker) against the text; no obsolete CatalogCubit/TrainingCubit, legacy catalog API, or ViewModel conventions remain in the current architecture documents.
- `dart run build_runner build` produced 7 outputs on first run but no tracked changes; immediate rerun wrote 0 outputs. No ARB source changed, so localization generation was not applicable. `dart format --output=none --set-exit-if-changed lib test tools integration_test` passed (231 files, 0 changed); `flutter analyze --no-pub` passed; `dart run tools/check_architecture.dart` verified 147 Dart files; `git diff --check` passed.
- Full non-manual regression suite `flutter test --coverage $(find test -name '*_test.dart' ! -path 'test/manual/*')`: 495 passed, 1 skipped. Startup controlled-dependency verification `flutter test test/app/startup/startup_cubit_test.dart test/app/startup/startup_error_screen_test.dart`: 12 passed. This suite includes persistence compatibility coverage for catalog/progress/preferences/secure settings/chat history and v1 backup fixtures. The existing Chrome keyboard scenario passed: `flutter test --platform chrome test/ui/chat_screen_test.dart --plain-name 'web Enter sends and Shift+Enter keeps a multiline draft'`.
- Limitations: integration smoke/device and platform builds/manual platform scenarios were not run; no device/emulator check is reported as passed.
