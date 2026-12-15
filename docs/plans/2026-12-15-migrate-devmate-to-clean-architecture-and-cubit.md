<!-- ralphex-base: a0dd08960c38179d8bce196150838566b80d56c0 -->

# Complete Devmate Migration to Clean Architecture + Cubit

<!-- plan-slug: migrate-devmate-to-clean-architecture-and-cubit -->

## Goal

Migrate Devmate to a unified, modular, feature-first Clean Architecture using Cubit, immutable Freezed states, automated dependency registration through injectable, and typed error handling through `Result<T>`.

Preserve existing functionality, user interface, user data, and compatibility with all supported platforms: Android, iOS, macOS, Windows, Web, and Telegram Mini App.

Establish an architectural foundation for future training improvements, weak-question review, and mock interviews without implementing those features as part of this migration.

## Context

The application currently uses a custom MVVM implementation:

- `TrainingViewModel`, `ChatViewModel`, and `VacancyViewModel` extend `ChangeNotifier`.
- `TopicCatalog` and `OpenAiCompatibleProvider` combine data management with UI notifications.
- Global preferences are managed through `ValueNotifier`.
- Dependencies are constructed manually in `main.dart`, `router.dart`, and individual classes.
- Some business logic resides directly in screen widgets.
- Progress and catalog persistence use serialized operation queues.
- Chat history is stored in Sembast, preferences and progress in SharedPreferences, and API keys in flutter_secure_storage.
- AI response generation supports streaming, cancellation, retries, and tool calling.
- Backups use the existing `devmate-backup` version 1 format.

The decision to avoid state management frameworks is documented in `docs/adr/0001-state-management-without-frameworks.md`. This migration supersedes that decision with a new ADR.

The project uses Dart 3.14, Flutter 3.50, and the standalone `material_ui` and `cupertino_ui` packages. The existing UI libraries and design system must remain in place.

## Scope

- Complete migration of application business state management to Cubit.
- Organization of functionality into independent feature modules.
- Separation of Domain, Data, and Presentation layers.
- Constructor-based dependency injection with injectable code generation.
- Immutable models and states.
- Typed errors and a unified result contract.
- Extraction of business logic from widgets.
- Preservation of existing data persistence contracts.
- Adaptation of existing tests and addition of Cubit tests.
- Updates to architectural documentation and code generation checks.

## Out of Scope

- Weak-question review and mock interviews.
- Changes to the XP calculation algorithm.
- UI redesign.
- Changes to the question catalog content.
- Changes to backup formats or existing database schemas.
- Replacement of Sembast, SharedPreferences, go_router, or AI providers.
- Cloud synchronization, authentication, or a dedicated backend.
- Changes to platform-specific build mechanisms, including SPM.
- Replacement of standard Flutter localization.

## Target Architecture

```text
lib/
├── app/
│   ├── app.dart
│   ├── bootstrap.dart
│   ├── router.dart
│   └── di/
│       ├── injection.dart
│       ├── injection.config.dart
│       └── external_module.dart
│
├── core/
│   ├── errors/
│   ├── result/
│   ├── design_system/
│   ├── widgets/
│   └── platform/
│
├── features/
│   ├── home/
│   ├── catalog/
│   ├── training/
│   ├── practice/
│   ├── search/
│   ├── settings/
│   ├── ai_settings/
│   ├── chat/
│   ├── chat_history/
│   ├── vacancy/
│   └── backup/
│
├── l10n/
└── main.dart
```

Typical feature module structure:

```text
features/training/
├── data/
│   ├── datasources/
│   ├── models/
│   ├── mappers/
│   └── repositories/
├── domain/
│   ├── entities/
│   ├── repositories/
│   └── usecases/
└── presentation/
    ├── cubit/
    ├── screens/
    └── widgets/
```

Create only the layers and directories each feature actually needs. Avoid empty modules, unnecessary proxy classes, and dedicated use cases for trivial getters.

### Architectural Rules

- Domain contains pure Dart code without Flutter, Cubit, DI, JSON, HTTP, or platform plugin dependencies.
- Repository interfaces belong to Domain; implementations belong to Data.
- Presentation depends on Domain and must not construct concrete Data implementations.
- Cross-feature dependencies go through public Domain contracts.
- Cubits must not depend directly on other Cubits.
- Shared data is distributed through shared repository instances and observable immutable snapshots.
- `get_it` is used at application composition boundaries, not as a service locator inside business logic.
- Cubit states are immutable and implemented using Freezed.
- DTOs use Freezed and json_serializable where compatible with existing serialization formats.
- Errors are localized in Presentation.
- `BuildContext`, navigation, dialogs, text controllers, animations, focus, and scrolling remain in the UI.
- Local `setState` is permitted for transient visual state.
- Platform-specific `Listenable` objects are permitted inside Flutter adapters but must not be used for business state management.
- Generated `.freezed.dart`, `.g.dart`, and `.config.dart` files are tracked in the repository and must not be edited manually.

## Implementation Steps

### Task 1: Establish the architectural foundation and code generation

**Files:**
- Modify: `pubspec.yaml`
- Modify: `pubspec.lock`
- Modify: `analysis_options.yaml` — only if necessary for generated files
- Create: `lib/core/result/result.dart`
- Create: `lib/core/errors/app_failure.dart`
- Create: `lib/app/di/injection.dart`
- Create: `lib/app/di/external_module.dart`
- Create: `lib/app/di/injection.config.dart` — generated
- Create: `test/core/result_test.dart`

- [x] Establish a baseline by running `flutter analyze` and the existing automated test suite.
- [x] Add versions of `bloc`, `flutter_bloc`, `get_it`, `injectable`, `freezed_annotation`, and `json_annotation` compatible with the project's Flutter and Dart versions.
- [x] Add `build_runner`, `injectable_generator`, `freezed`, `json_serializable`, `bloc_test`, and `mocktail` as development dependencies.
- [x] Verify compatibility between code generators and existing dependencies without introducing unnecessary `dependency_overrides`.
- [x] Implement a custom sealed `Result<T>` contract with `Success<T>` and `Failure<T>` variants.
- [x] Implement typed failures for storage, validation, networking, configuration, and cancellation, allowing feature-specific error specialization.
- [x] Keep localized strings, API keys, and raw sensitive provider diagnostics out of failure objects.
- [x] Configure injectable and external dependency registration with support for isolated test configurations.
- [x] Verify code generation using `dart run build_runner build`.
- [x] Test successful results, failures, and operations without a return value.

## Execution Notes

- Resolved versions (Dart 3.14 / Flutter 3.50, no `dependency_overrides` added): `bloc 9.2.3`, `flutter_bloc 9.1.3`, `get_it 9.3.0`, `injectable 3.0.0`, `freezed_annotation 3.1.0`, `json_annotation 4.12.0`; dev: `build_runner 2.16.2`, `injectable_generator 3.1.4`, `freezed 4.0.3`, `json_serializable 6.15.2`, `bloc_test 10.0.2`, `mocktail 1.0.5` (analyzer 14.7.0, source_gen 4.3.1, build 4.0.11 satisfy all constraints).
- The injectable-generated `init` extension is synchronous (returns `GetIt`); `configureDependencies` remains `Future<void>` for forward compatibility. External registrations run before the generated initializer so generated factories can reference them.
- `analysis_options.yaml` needed no changes: the generated `injection.config.dart` carries `ignore_for_file: type=lint`.
- Baseline: `flutter analyze` clean and 267 tests passing (1 skipped) at commit `a0dd089`. After this task: analyzer clean, 278 tests passing (267 + 11 new `Result` tests, same 1 skip). Rerunning `build_runner` produced 0 outputs (deterministic generation).

### Task 2: Extract the application composition root and shared UI layer

**Files:**
- Modify: `lib/main.dart`
- Move: `lib/router.dart` → `lib/app/router.dart`
- Create: `lib/app/app.dart`
- Create: `lib/app/bootstrap.dart`
- Move: `lib/ui/design_system.dart` → `lib/core/design_system/design_system.dart`
- Move: `lib/ui/platform_ui.dart` → `lib/core/widgets/platform_ui.dart`
- Move: `lib/ui/settings_scaffold.dart` → `lib/core/widgets/settings_scaffold.dart`
- Move: `lib/platform/` → `lib/core/platform/`
- Modify: `lib/app/di/`
- Modify: affected imports in `lib/`, `test/`, and `integration_test/`

- [x] Reduce `main.dart` to the application entry point.
- [x] Move dependency initialization and initial data loading into `bootstrap.dart`.
- [x] Move `DevmateApp` into `app.dart`.
- [x] Preserve the initialization order for user preferences, catalog language selection, and progress loading.
- [x] Preserve a single router instance across theme and locale changes.
- [x] Preserve existing URLs, route parameters, transitions, deep links, and back-navigation behavior.
- [x] Preserve Telegram Mini App integration, host theme precedence, navigation handling, and the `ready()` call.
- [x] Move shared UI components without changing their visual appearance.
- [x] Wire existing dependencies through the new composition root while temporarily retaining ViewModels that have not yet been migrated.
- [x] Update affected imports and test factories together with each file move.
- [x] Define ownership and lifetimes for application-scoped and screen-scoped dependencies, preventing unnecessary recreation and double disposal.

### Execution Notes

- All moves done with `git mv` to preserve history: `lib/router.dart` → `lib/app/router.dart`, `lib/ui/design_system.dart` → `lib/core/design_system/design_system.dart`, `lib/ui/platform_ui.dart` → `lib/core/widgets/platform_ui.dart`, `lib/ui/settings_scaffold.dart` → `lib/core/widgets/settings_scaffold.dart`, `lib/platform/` → `lib/core/platform/`. The router body and `DevmateApp` are byte-identical to the originals apart from imports and new doc comments; no visual or behavioral changes.
- The old `import '../l10n/l10n.dart';` in `lib/router.dart` relied on relative-URI fallback resolution from `lib/`; from `lib/app/router.dart` it now resolves directly to `lib/l10n/l10n.dart`.
- DI wiring: `external_module.dart` registers the host `AppEnvironment` as an application-scoped singleton; `bootstrap()` runs `configureDependencies()` once and resolves it with `getIt<AppEnvironment>()`. Legacy dependencies (preferences, AI settings, catalog, training ViewModel, chat history, preference notifiers) depend on runtime values (saved language, theme, AI flag), so they are still constructed explicitly in `bootstrap()` — the single composition root — and move to injectable registrations in their feature tasks. ViewModels are retained as planned.
- The router signature is unchanged, including the temporary `chatHistory ??= ChatHistoryRepository()` default, so existing tests and behavior stay intact; removing that hidden construction remains for the final boundary-enforcement task.
- Ownership and lifetimes are documented in `bootstrap.dart` (application-scoped vs screen-scoped dependencies, single router owned by `DevmateApp`), `app.dart`, and `external_module.dart` (host environment owned by the container, never recreated or disposed by screens).
- Validation: `dart run build_runner build` deterministic (no new outputs), `dart format --set-exit-if-changed` clean, `flutter analyze` clean, and 278 tests passing (1 skipped) across `test/core`, `test/data`, `test/ui`, `test/platform`, `test/widget_test.dart`, `test/visual_test.dart` — same totals as the Task 1 baseline.
- Not runnable in this environment (recorded, non-blocking): `integration_test/app_smoke_test.dart` needs a connected device/emulator; platform builds and manual UI verification remain separate checks.

### Task 3: Migrate global preferences to SettingsCubit

**Files:**
- Move and split: `lib/data/app_preferences.dart`
- Move: `lib/ui/settings_screen.dart`
- Create: `lib/features/settings/domain/entities/app_preferences.dart`
- Create: `lib/features/settings/domain/repositories/preferences_repository.dart`
- Create: `lib/features/settings/data/datasources/preferences_local_datasource.dart`
- Create: `lib/features/settings/data/repositories/preferences_repository_impl.dart`
- Create: `lib/features/settings/presentation/cubit/settings_cubit.dart`
- Create: `lib/features/settings/presentation/cubit/settings_state.dart`
- Create: `lib/features/settings/presentation/screens/settings_screen.dart`
- Modify: `lib/app/app.dart`, `lib/app/bootstrap.dart`, `lib/app/router.dart`, `lib/app/di/`
- Modify: `lib/core/widgets/platform_ui.dart` and existing `aiDisabled` consumers
- Adapt: `test/data/app_preferences_test.dart`, `test/ui/settings_screen_test.dart`, `test/widget_test.dart`

- [x] Extract Flutter-independent types for language, theme, and AI availability.
- [x] Move conversions to `Locale` and `ThemeMode` into Presentation.
- [x] Preserve the `app.locale`, `app.theme`, and `app.aiDisabled` storage keys and their existing values.
- [x] Create an application-scoped `SettingsCubit` with immutable Freezed state.
- [x] Move preference loading, persistence, and error handling out of widgets.
- [x] Replace global preference `ValueNotifier` instances with `BlocBuilder` and `BlocSelector` subscriptions.
- [x] Preserve immediate application of theme and interface language changes, as well as the existing catalog language refresh behavior.
- [x] Preserve the visibility rules for AI functionality across all screens when AI is disabled.
- [x] Maintain compatibility with existing backup preference restoration through the new repository contract.
- [x] Verify preference restoration after restart and Telegram host theme precedence.

### Execution Notes

- The migration was implemented in commit `018a62c` (feature files under `lib/features/settings/` created as listed, plus `presentation/preferences_locale.dart` holding the `Locale`/`ThemeMode` extensions; `lib/data/app_preferences.dart` and `lib/ui/settings_screen.dart` removed; `app.dart` drives theme/locale via `BlocBuilder`, the router wraps AI-aware screens in `_aiAware` `BlocSelector`s, `bootstrap.dart` creates and registers the application-scoped `SettingsCubit`, and `data_settings_screen.dart` consumes the `PreferencesRepository` contract for backups).
- Retry fix: the first full-suite run after `018a62c` exposed 6 regressions (widget, swipe-back, and chat screen tests) caused by `PreferencesLocalDatasource` constructing `SharedPreferencesAsync()` eagerly in its constructor — the router's hidden default settings stack (`createRouter` line with `SettingsCubit(PreferencesRepositoryImpl(PreferencesLocalDatasource()))`) triggered `Bad state: The SharedPreferencesAsyncPlatform instance must be set` in tests without storage setup. Fixed by opening storage lazily on first access (same memoized-lazy pattern as `ChatHistoryRepository`); production behavior is unchanged because bootstrap still loads preferences at startup. All 6 tests verified failing at `018a62c` and passing at base `f1cbcbe`, then passing after the fix.
- The 3 suite skips are pre-existing and intentional (`skip: kIsWeb` in `chat_screen_test.dart`, 2 conditional skips in the pre-existing manual `real_topic_generation_test.dart` that was outside the Task 1/2 baseline selection); the manual file is unchanged by this task.
- Validation: `dart run build_runner build` deterministic (0 outputs), `dart format --set-exit-if-changed` clean, `flutter analyze` clean, full `flutter test` suite 283 passing / 3 skipped / 0 failing. Preference restoration after restart is covered by in-memory-storage tests (saved AI-disabled choice restores on open, saved theme/language read-back, backup import restores settings); Telegram host theme precedence is preserved by code (`effectiveThemeMode(saved, host) => host ?? saved` with the host mode taking precedence in both `DevmateApp` branches).
- Not runnable in this environment (recorded, non-blocking): on-device restart restoration and real Telegram Mini App host-theme verification require a connected device/emulator.

### Task 4: Extract catalog Domain and Data layers and introduce CatalogCubit

**Files:**
- Move and split: `lib/data/topic_catalog.dart`
- Move: `lib/domain/question.dart`
- Move: `lib/data/question_catalog.dart` through its generator
- Move: `lib/ui/edit_topic_screen.dart`
- Create: `lib/features/catalog/domain/entities/`
- Create: `lib/features/catalog/domain/repositories/catalog_repository.dart`
- Create: `lib/features/catalog/domain/usecases/`
- Create: `lib/features/catalog/data/datasources/`
- Create: `lib/features/catalog/data/models/`
- Create: `lib/features/catalog/data/mappers/`
- Create: `lib/features/catalog/data/repositories/catalog_repository_impl.dart`
- Create: `lib/features/catalog/presentation/cubit/catalog_cubit.dart`
- Create: `lib/features/catalog/presentation/cubit/catalog_state.dart`
- Create: `lib/features/catalog/presentation/screens/edit_topic_screen.dart`
- Modify: `tools/generate_catalog.py`
- Modify: `.github/workflows/ci.yml` — generated catalog verification path
- Modify: `lib/app/di/`, `lib/app/bootstrap.dart`, `lib/app/router.dart`
- Modify: existing catalog consumers in `lib/ui/`, `lib/data/chat_tools.dart`, `test/`, and `integration_test/`

- [x] Extract immutable `InterviewQuestion` and `InterviewTopic` entities.
- [x] Preserve stable identifiers for built-in and user-defined questions.
- [x] Move built-in catalog generation to `lib/features/catalog/data/datasources/question_catalog.dart`, updating the generator and its freshness check.
- [x] Separate the built-in catalog, local storage, user data DTOs, and catalog composition rules.
- [x] Preserve existing SharedPreferences keys for user topics, additional questions, and catalog overrides.
- [x] Extract creation, editing, deletion, question addition, and catalog restoration into Domain contracts and their corresponding implementations.
- [x] Preserve the serialized `_enqueueMutation` queue or an equivalent mechanism preventing concurrent mutations from interleaving.
- [x] Establish a single source of truth for the catalog with access to the current snapshot and observable updates.
- [x] Move catalog display and editing state into Cubits.
- [x] Remove the catalog repository's dependency on `ChangeNotifier`.
- [x] Update existing screens, search, AI tools, import functionality, and training models to use the new contract without breaking intermediate application states.
- [x] Preserve JSON validation, duplicate handling, user modifications, and deleted questions.
- [x] Adapt `test/data/topic_catalog_test.dart` and `test/ui/edit_topic_screen_test.dart`, and add CatalogCubit state tests.

### Execution Notes

- Structure: entities (`InterviewQuestion`, `InterviewTopic`, `CatalogOverrides` value object) in `lib/features/catalog/domain/entities/`, pure composition rules in `domain/usecases/compose_catalog.dart` (`composeCatalog`, `applyOverrides`, `appendExtraQuestions`, `nextUniqueTitle` — exactly the old `topics` getter logic), the `CatalogRepository` contract in `domain/repositories/`. Data: `LocalUserTopicsDataSource` (`@lazySingleton`, lazy `SharedPreferencesAsync` open, keys `devmate.user_topics.v1` / `devmate.user_questions.v1` / `devmate.catalog_overrides.v1` preserved), the generated catalog at `data/datasources/question_catalog.dart`, validating DTOs in `data/models/user_topic_models.dart`, format-preserving JSON in `data/models/catalog_payloads.dart` (`parseImportTopics`, `parseRestoreTopics`, overrides codec), and `CatalogRepositoryImpl` in `data/repositories/`. DTOs stay plain validating classes instead of Freezed because the storage contract tolerates partial documents and skips broken entries silently; the Cubit state is Freezed as required.
- `CatalogRepositoryImpl` preserves the `_enqueueMutation` queue verbatim (persist first, then swap in-memory state, so failed writes never change the visible catalog) and replaces `ChangeNotifier` with a synchronous broadcast `updates` stream, keeping the old notification timing. `CatalogCubit` starts aligned with the repository snapshot (so a fresh instance already exposes the built-in catalog), subscribes to `updates`, and exposes its `repository` (same pattern as `SettingsCubit.repository`); screens read/mutate through the repository and rebuild via `BlocBuilder<CatalogCubit, CatalogState>`.
- Generator/CI: `tools/generate_catalog.py` now writes the new datasources path with entity imports; the CI freshness check (`.github/workflows/ci.yml`) verifies the new path. Rerunning the generator reproduces the committed file byte-for-byte except tracked-input changes.
- Consumers: `TrainingViewModel`, `ChatTools`, `ChatViewModel`, `ChatScreen`, and `DataSettingsScreen` now depend on the `CatalogRepository` contract; `HomeScreen`, `TopicScreen`, `SearchScreen`, `VacancyScreen`, and the moved `EditTopicScreen` receive the application-scoped `CatalogCubit`. `bootstrap()` resolves the datasource from the DI container, builds the repository with the saved catalog language, registers the application-scoped `CatalogCubit` in `get_it`, and preserves the loading order (preferences -> catalog language -> catalog load -> progress load). The router's hidden catalog default is gone (the cubit is a required `createRouter` argument); the hidden settings default remains until the final boundary task.
- On HomeScreen the question-total header moved inside the catalog `BlocBuilder`, so it now refreshes with the snapshot instead of going stale until the next parent rebuild (previously only the merged ListenableBuilder subtree updated).
- Validation: `dart run build_runner build` deterministic (0 outputs on rerun; only `injection.config.dart` gained the datasource registration), `dart format --set-exit-if-changed` clean, `flutter analyze` clean, and `flutter test test/core test/data test/features test/ui test/platform test/widget_test.dart test/visual_test.dart` = 285 passing / 1 skipped / 0 failing (baseline 281 passing / 1 skip for the same selection plus 4 new CatalogCubit tests). The selected-suite baseline corresponds to the Task 3 full-suite numbers minus the two intentionally skipped manual tests, which are unchanged.
- Not runnable in this environment (recorded, non-blocking): `integration_test/app_smoke_test.dart` was updated to the new contract and compiles, but needs a connected device/emulator; platform builds and manual UI verification remain separate checks.

### Task 5: Migrate training progress to TrainingCubit

**Files:**
- Move and split: `lib/data/progress_repository.dart`
- Replace: `lib/ui/training_view_model.dart`
- Create: `lib/features/training/domain/entities/training_progress.dart`
- Create: `lib/features/training/domain/repositories/progress_repository.dart`
- Create: `lib/features/training/domain/usecases/record_answer.dart`
- Create: `lib/features/training/domain/usecases/reset_progress.dart`
- Create: `lib/features/training/domain/usecases/restore_progress.dart`
- Create: `lib/features/training/data/datasources/progress_local_datasource.dart`
- Create: `lib/features/training/data/repositories/progress_repository_impl.dart`
- Create: `lib/features/training/presentation/cubit/training_cubit.dart`
- Create: `lib/features/training/presentation/cubit/training_state.dart`
- Modify: `lib/app/bootstrap.dart`, `lib/app/router.dart`, `lib/app/di/`
- Modify: `lib/ui/home_screen.dart`, `lib/ui/topic_screen.dart`, `lib/ui/practice_screen.dart`, `lib/ui/data_settings_screen.dart`
- Modify: `lib/data/chat_tools.dart`, `lib/data/data_transfer.dart`
- Adapt: `test/ui/training_view_model_test.dart`, related widget tests, and `integration_test/app_smoke_test.dart`

- [x] Preserve the `devmate.progress.v1` format without requiring user data migration.
- [x] Extract XP calculation and progress rules from the ViewModel.
- [x] Preserve existing 5 and 10 XP scores, best-score precedence, and protection against earning additional points by repeating the same answer.
- [x] Preserve filtering of questions that no longer exist in the catalog.
- [x] Move the `mergeScores` logic into the training Domain layer and update existing callers.
- [x] Implement a shared progress repository with observable snapshots and serialized writes.
- [x] Do not publish a successfully saved result until persistence completes.
- [x] Implement TrainingCubit to load progress, expose it to the UI, and handle progress-related states.
- [x] Migrate all screens and question completion callbacks to the new contracts.
- [x] Remove direct construction of `LocalProgressRepository` inside the `get_progress` AI tool; inject the existing repository contract while preserving the tool's response format.
- [x] Remove `TrainingViewModel` after migrating all consumers.
- [x] Verify concurrent writes, persistence failures, topic resets, full progress resets, and progress restoration.

### Execution Notes

- Structure: `TrainingProgress` entity (immutable score snapshot with `points`/`completed`/`completedIn`/`scoreFor`) and the rich `ProgressRepository` contract (snapshot + `updates` stream + `load`/`recordAnswer`/`resetTopicProgress`/`resetProgress`/`restoreProgress`) in `lib/features/training/domain/`; XP rules extracted verbatim into pure use cases (`applyRecordedAnswer` with the 5/10 constants, `clearTopicProgress`, `clearAllProgress`, `sanitizeRestoredScores`, `mergeScores` — moved here from `data_transfer.dart`, whose copy and its tests moved to `test/features/training/merge_scores_test.dart`). Data: `LocalProgressDatasource` (`@lazySingleton`, lazy storage open, key `devmate.progress.v1` and the tolerant 5/10 JSON parsing preserved byte-for-byte from the old `LocalProgressRepository`) and `ProgressRepositoryImpl` (the old `_enqueueWrite` queue preserved: persist first, then swap the snapshot and fire `updates`, so a published snapshot is always durable and a failed write never changes visible progress).
- `TrainingCubit` follows the `SettingsCubit`/`CatalogCubit` pattern: starts aligned with the repository snapshot, subscribes to `updates`, exposes `repository` for AI tools, mirrors the old ViewModel semantics (record-vs-record rejected while one is in flight, `record` reports `answerSave` through state, load failures report `progressLoad`, reset/restore failures rethrow to screens, `TrainingError` enum kept with both values).
- Wiring: `bootstrap()` builds the repository from the DI datasource plus the loaded `CatalogRepository` (unknown-question filtering preserved), registers repository + cubit in `get_it`, and keeps the loading order (preferences -> catalog language -> catalog load -> progress load). `createRouter` now takes the `TrainingCubit` first; `app.dart` was additionally updated because the router signature change forces its constructor (small, necessary, reversible dependency). `ChatTools` no longer constructs `LocalProgressRepository` inside `get_progress`: the repository contract is threaded `router -> ChatScreen -> ChatViewModel -> ChatTools` (mirroring how the catalog flows), so `chat_screen.dart`/`chat_view_model.dart` gained a nullable `progress` parameter beyond the plan's file list — recorded here as a necessary dependency of the injection checkbox; the tool response format is unchanged.
- Screens: `HomeScreen` swapped the `ListenableBuilder` for a `BlocBuilder<TrainingCubit, TrainingState>` at the same position; `PracticeScreen` uses `BlocBuilder` for the saving-dependent buttons and XP label and reads scores through the state; `TopicScreen`/`DataSettingsScreen` read mutations and snapshots through the cubit with unchanged error/notice flows.
- Tests: `test/ui/training_view_model_test.dart` moved to `test/features/training/training_cubit_test.dart` and now runs the original scenarios (queueing, concurrency, persistence failures, orphan filtering) against the real `ProgressRepositoryImpl` over a fake datasource, plus new restore and load-failure checks; shared fakes live in `test/support/fake_progress_repository.dart` (repository and datasource level); widget/visual/chat/swipe/practice/topic/settings tests migrated to the cubit with the catalog-attached wiring preserved where the old ViewModel received a `catalogRepository` (restore filtering depends on it); new `progress_local_datasource_test.dart` proves a pre-migration `devmate.progress.v1` document still loads unchanged.
- Validation: `dart run build_runner build` deterministic (0 outputs on rerun; only `injection.config.dart` gained the datasource registration), `dart format --set-exit-if-changed` clean, `flutter analyze` clean (covers `integration_test/` compilation), and `flutter test test/core test/data test/features test/ui test/platform test/widget_test.dart test/visual_test.dart` = 296 passing / 1 skipped / 0 failing (Task 4 baseline for the same selection: 285 passing / 1 skip; net +11 from the new training tests, all previous checks preserved). Business-rule checks are covered by automated tests: repeat answers never add XP, 5 improves to 10, 10 never decreases, failed writes are not reported as saved, concurrent writes queue, deleted questions are excluded.
- Not runnable in this environment (recorded, non-blocking): `integration_test/app_smoke_test.dart` was migrated to the new contracts and compiles but needs a connected device/emulator; on-device restart restoration, platform builds, and manual UI verification remain separate checks.

### Task 6: Migrate the home screen, topics, practice, and search

**Files:**
- Move and split: `lib/ui/home_screen.dart`
- Move: `lib/ui/topic_screen.dart`
- Move and split: `lib/ui/practice_screen.dart`
- Move: `lib/ui/search_screen.dart`
- Move: `lib/data/catalog_search.dart`
- Create: `lib/features/home/presentation/`
- Create: `lib/features/catalog/presentation/screens/topic_screen.dart`
- Create: `lib/features/practice/domain/`
- Create: `lib/features/practice/presentation/cubit/practice_cubit.dart`
- Create: `lib/features/practice/presentation/cubit/practice_state.dart`
- Create: `lib/features/practice/presentation/screens/practice_screen.dart`
- Create: `lib/features/search/domain/usecases/search_catalog.dart`
- Create: `lib/features/search/presentation/`
- Modify: `lib/app/router.dart`, `lib/app/di/`
- Adapt: `test/ui/practice_discuss_test.dart`, `test/ui/topic_screen_test.dart`, `test/data/catalog_search_test.dart`, `test/visual_test.dart`, `test/widget_test.dart`, `integration_test/app_smoke_test.dart`

- [x] Extract selection of the next unanswered question from `_continue` and the topic screen into shared Domain logic.
- [x] Preserve the current topic progression order and behavior when the entire catalog has been completed.
- [x] Move the `answer`, `compare`, `rewrite`, and `finished` stages from widget state into PracticeCubit.
- [x] Preserve answer entry, reference comparison, answer reformulation, self-assessment, and progression to the next question.
- [x] Submit results through the shared progress repository and its `applyRecordedAnswer` rules without creating an independent progress store.
- [x] Preserve the AI question discussion flow, draft transfer, and question completion following successful confirmation through chat.
- [x] Preserve the existing `/topic/:topicId/practice/:index` and `/chat/question/:topicId/:index` routes.
- [x] Move catalog search and filtering into pure Domain logic and manage search results through SearchCubit.
- [x] Keep `TextEditingController`, `ScrollController`, focus, and navigation outside Cubits.
- [x] Split large screens into feature-local widgets without changing layout or visual appearance.
- [x] Verify all PracticeCubit transitions and ensure that persistence failures do not advance the session to the next question.

### Task 7: Extract AI settings and AI service contracts

**Files:**
- Move and split: `lib/data/llm_settings.dart`
- Move and split: `lib/ui/ai_settings_screen.dart`
- Modify: `lib/data/llm_chat_provider.dart`, `lib/data/chat_tools.dart`
- Create: `lib/features/ai_settings/domain/entities/`
- Create: `lib/features/ai_settings/domain/repositories/`
- Create: `lib/features/ai_settings/data/datasources/`
- Create: `lib/features/ai_settings/data/repositories/`
- Create: `lib/features/ai_settings/presentation/cubit/ai_settings_cubit.dart`
- Create: `lib/features/ai_settings/presentation/cubit/ai_settings_state.dart`
- Create: `lib/features/ai_settings/presentation/screens/ai_settings_screen.dart`
- Modify: `lib/app/di/`, `lib/app/router.dart`, and AI settings consumers
- Adapt: `test/data/llm_settings_test.dart`, `test/data/build_defaults_test.dart`, `test/support/memory_secure_storage.dart`, `test/ui/settings_screen_test.dart`

- [x] Separate provider configuration, domain settings, secure storage, and compile-time defaults.
- [x] Preserve all existing AI providers, search providers, presets, endpoints, and custom configurations.
- [x] Preserve existing flutter_secure_storage keys and macOS Keychain options.
- [x] Preserve configuration through `--dart-define-from-file=config/local.json` and the precedence of saved settings, including explicitly cleared keys.
- [x] Move loading, provider selection, persistence, and connectivity checks into AiSettingsCubit and Domain contracts.
- [x] Preserve independent results for LLM and search API connectivity checks.
- [x] Prevent API keys from appearing in automatically generated `toString` output, diagnostics, BlocObserver logs, and serialized states.
- [x] Preserve the distinction between configuration, network, CORS, and provider-specific errors.
- [x] Update existing settings consumers, including chat, vacancy analysis, and backups.
- [x] Verify configuration precedence using dummy credentials without contacting paid services.

### Task 8: Migrate chat history to Clean Architecture

**Files:**
- Move and split: `lib/data/chat_history_repository.dart`
- Move: `lib/data/chat_history_factory_io.dart`
- Move: `lib/data/chat_history_factory_web.dart`
- Move: `lib/ui/chat_history_screen.dart`
- Modify: `lib/data/llm_chat_provider.dart`, `lib/ui/chat_view_model.dart`, `lib/data/data_transfer.dart`
- Create: `lib/features/chat/domain/entities/chat_message.dart`
- Create: `lib/features/chat_history/domain/`
- Create: `lib/features/chat_history/data/`
- Create: `lib/features/chat_history/presentation/cubit/chat_history_cubit.dart`
- Create: `lib/features/chat_history/presentation/cubit/chat_history_state.dart`
- Create: `lib/features/chat_history/presentation/screens/chat_history_screen.dart`
- Modify: `lib/app/di/`, `lib/app/router.dart`
- Adapt: `test/data/chat_history_repository_test.dart`, `test/ui/chat_history_screen_test.dart`, `test/ui/chat_view_model_test.dart`

- [x] Extract independent Domain entities for messages, saved conversations, and chat archives.
- [x] Separate mutable internal streaming provider data from immutable message snapshots consumed by history and the UI.
- [x] Extract Sembast DTOs and mappings while preserving existing field names, identifiers, database paths, and date formats.
- [x] Preserve conditional selection of IO and Web database implementations.
- [x] Move chat creation, retrieval, deletion, and listing into repositories and corresponding use cases.
- [x] Preserve transactions, `saveInterruptedIfPending`, protection against overwriting newer responses, and imported conversation merge rules.
- [x] Implement ChatHistoryCubit and migrate the history screen.
- [x] Adapt the existing chat implementation through explicit message conversion without changing streaming behavior.
- [x] Verify loading existing conversations, deletion, reopening, and duplicate-free imports.

### Task 9: Migrate AI chat and tools to ChatCubit

**Files:**
- Move and split: `lib/data/llm_chat_provider.dart`
- Move and split: `lib/data/chat_tools.dart`
- Move: `lib/data/topic_draft.dart`
- Replace: `lib/ui/chat_view_model.dart`
- Move and split: `lib/ui/chat_screen.dart`
- Move: `lib/ui/reply_preview.dart`
- Create: `lib/features/chat/domain/repositories/`
- Create: `lib/features/chat/domain/usecases/`
- Create: `lib/features/chat/data/`
- Create: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Create: `lib/features/chat/presentation/cubit/chat_state.dart`
- Create: `lib/features/chat/presentation/screens/chat_screen.dart`
- Create: `lib/features/chat/presentation/widgets/`
- Modify: `lib/app/router.dart`, `lib/app/di/`, `lib/ui/vacancy_view_model.dart`
- Adapt: `test/data/llm_chat_provider_test.dart`, `test/data/llm_chat_provider_cancel_test.dart`, `test/data/llm_tool_loop_test.dart`, `test/data/chat_tools_test.dart`, `test/data/topic_draft_test.dart`
- Adapt: `test/ui/chat_view_model_test.dart`, `test/ui/chat_screen_test.dart`, `test/ui/reply_preview_test.dart`, `test/manual/`

- [x] Extract a pure Domain AI session contract without dependencies on `Listenable`, Flutter, or openai_dart types.
- [x] Define streaming response events covering initialization, text updates, completion, failure, and interruption.
- [x] Preserve incremental response generation through `Stream` rather than waiting for the entire response.
- [x] Move concrete HTTP clients, request construction, and tool calling into Data.
- [x] Preserve all existing AI tools, question access restrictions, user confirmation requirements, and data exchange formats.
- [x] Inject AI tool dependencies through constructors instead of constructing repository instances during tool execution.
- [x] Preserve topic creation, question addition, answer replacement, and AI-assisted question completion.
- [x] Implement ChatCubit with immutable states for loading, readiness, generation, errors, and persistence.
- [x] Preserve persistence of the pending response before sending a request, retrying the latest failed request, and handling interrupted generation.
- [x] Preserve deferred settings reload during active generation.
- [x] Ensure subscription cancellation and AI session disposal when the Cubit closes, including when the user leaves the screen during a request.
- [x] Prevent concurrent requests within the same session and stale state emissions after disposal.
- [x] Replace direct screen subscriptions to `ChatSession` with Cubit state subscriptions, preserving new-message tracking and scrolling behavior.
- [x] Use `BlocSelector` and `buildWhen` to update the streaming message locally without rebuilding the entire chat for every response fragment.
- [x] Preserve multiline input, keyboard submission, copying, native sharing, Markdown rendering, links, and message actions.
- [x] Adapt the existing vacancy model and test session implementations to the new contract within this task.
- [x] Remove `ChatViewModel` and the AI provider's `ChangeNotifier` notification mechanism after migrating all consumers.

The legacy ViewModel remains only as a test-side baseline; remove it and the temporary compatibility exports and `Listenable` shims during Task 12 after equivalent Cubit coverage is established.

### Task 10: Migrate vacancy analysis to VacancyCubit

**Files:**
- Replace: `lib/ui/vacancy_view_model.dart`
- Move and split: `lib/ui/vacancy_screen.dart`
- Create: `lib/features/vacancy/domain/usecases/`
- Create: `lib/features/vacancy/presentation/cubit/vacancy_cubit.dart`
- Create: `lib/features/vacancy/presentation/cubit/vacancy_state.dart`
- Create: `lib/features/vacancy/presentation/screens/vacancy_screen.dart`
- Modify: `lib/app/router.dart`, `lib/app/di/`
- Adapt: `test/ui/vacancy_view_model_test.dart`, `test/ui/vacancy_screen_test.dart`

- [x] Extract vacancy-based question generation into a dedicated use case using the shared AI Domain contract.
- [x] Implement idle, generating, preview, saving, and failure states using Freezed.
- [x] Preserve generation cancellation and protection against stale results from previous requests.
- [x] Preserve the ability to remove individual proposed questions before confirmation.
- [x] Save the generated topic through the shared catalog contract only after explicit user confirmation.
- [x] Verify malformed model responses, missing configuration, cancellation, and persistence failures.
- [x] Remove `VacancyViewModel` after migrating all consumers.

### Task 11: Extract import, export, and backup functionality into BackupCubit

**Files:**
- Move and split: `lib/data/data_transfer.dart`
- Move: `lib/data/transfer_defaults.dart`
- Move: `lib/data/transfer_file_writer.dart`
- Move: `lib/data/transfer_file_writer_io.dart`
- Move: `lib/data/transfer_file_writer_web.dart`
- Move and split: `lib/ui/data_settings_screen.dart`
- Create: `lib/features/backup/domain/entities/`
- Create: `lib/features/backup/domain/repositories/`
- Create: `lib/features/backup/domain/usecases/`
- Create: `lib/features/backup/data/`
- Create: `lib/features/backup/presentation/cubit/backup_cubit.dart`
- Create: `lib/features/backup/presentation/cubit/backup_state.dart`
- Create: `lib/features/backup/presentation/screens/data_settings_screen.dart`
- Modify: `lib/app/router.dart`, `lib/app/di/`
- Adapt: `test/data/data_transfer_test.dart`, `test/data/transfer_defaults_test.dart`, `test/ui/settings_screen_test.dart`

- [x] Extract Domain use cases for catalog export, question import, backup creation, restoration, merging, and resetting.
- [x] Move coordination between catalog, progress, preferences, and chat history from widgets into corresponding use cases.
- [x] Preserve the `devmate-backup` version 1 format and compatibility with previously generated files.
- [x] Preserve upfront validation of backup structure and catalog content before applying mutations.
- [x] Preserve the distinction between replacement and merging, including stable identifiers and best-score precedence.
- [x] Preserve the distinction between an omitted chat history field and an explicitly supplied empty list.
- [x] Exclude API keys and sensitive diagnostics from exported data.
- [x] Preserve platform-specific file reading, native sharing, and Windows Save As behavior.
- [x] Treat system dialog cancellation as a normal outcome rather than an error.
- [x] Preserve the current scope of full reset, progress reset, and restoration operations without deleting additional data.
- [x] Ensure related screens receive updates through shared repositories after successful changes and accurately report partial failures during sequential restoration.
- [x] Implement BackupCubit while keeping confirmation dialogs, system navigation, and result presentation in the UI.
- [x] Verify restoration of files created before the architectural migration.

### Task 12: Complete the migration and enforce architectural boundaries

**Files:**
- Modify: `lib/app/di/injection.dart`, `lib/app/di/external_module.dart`, `lib/app/router.dart`, `lib/app/bootstrap.dart`
- Modify: `ARCHITECTURE.md`
- Modify: `CONTRIBUTING.md`
- Modify: `README.md` — current technical paths and code generation setup
- Modify: `docs/adr/0001-state-management-without-frameworks.md`
- Modify: `docs/adr/README.md`
- Create: `docs/adr/0007-feature-first-clean-architecture-and-cubit.md`
- Modify: `.github/workflows/ci.yml`
- Modify: affected tests and remaining imports in `lib/`, `test/`, and `integration_test/`

- [x] Remove temporary compatibility adapters, remaining legacy ViewModels, duplicate implementations, and obsolete imports.
- [x] Remove the old `lib/ui/`, `lib/data/`, `lib/domain/`, and `lib/platform/` directories after migrating all files still in use.
- [x] Verify that Domain classes, repositories, use cases, and Cubits do not directly access `get_it`.
- [x] Verify that Domain has no dependencies on Flutter, platform plugins, concrete storage implementations, or network clients.
- [x] Verify that screens do not construct concrete repository implementations.
- [x] Verify correct ownership and disposal of Cubit instances, subscriptions, network clients, and database connections.
- [x] Preserve existing test paths and names referenced by CI or update the corresponding commands alongside any changes.
- [x] Add CI verification for Freezed, json_serializable, and injectable code generation freshness, including detection of newly generated untracked files.
- [x] Preserve existing formatting, localization, catalog freshness, automated test, and Web scenario checks.
- [x] Update architectural documentation, the project structure description, feature development guidelines, and code generation commands.
- [x] Mark ADR-0001 as superseded by ADR-0007 without removing the historical decision.
- [x] Complete the final verification of all existing automated scenarios.

## Validation

### Automated checks after each task

```bash
dart run build_runner build
dart format --output=none --set-exit-if-changed lib test tools integration_test
flutter analyze
flutter test test/core test/data test/features test/ui test/platform test/widget_test.dart test/visual_test.dart
```

Update the list of test paths as tests move, preserving all existing checks.

Run tests that make real AI requests under `test/manual/` separately and only with appropriate authorization and configuration. Do not use real API keys in automated tests.

### Final automated checks

```bash
flutter pub get
flutter gen-l10n
dart run build_runner build
flutter analyze
flutter test --coverage
flutter test --platform chrome test/ui/chat_screen_test.dart \
  --plain-name 'web Enter sends and Shift+Enter keeps a multiline draft'
```

Run the complete `flutter test --coverage` command in an environment without active paid manual-test configuration, or explicitly exclude `test/manual/`.

Verify deterministic code generation: rerunning generators without changing source files must not produce additional changes.

### Build verification

On available hosts with the corresponding SDKs:

```bash
flutter build web
flutter build apk --debug
flutter build macos --debug
flutter build ios --simulator
flutter build windows
```

Windows builds must be verified on Windows. Record unavailable platform checks separately; they must not block independent implementation tasks on macOS. Never mark them as passed without actually running them.

### Business logic verification

- Repeating a question does not increase XP beyond the existing maximum.
- A 5 XP score can improve to 10 XP.
- A 10 XP score cannot decrease after a subsequent assessment.
- A failed persistence operation is not reported as successfully saved.
- Concurrent catalog mutations are not lost.
- Deleted questions are excluded from new progress calculations.
- Import and restoration preserve the existing data handling rules.
- Preferences, catalog, progress, and chat history remain readable from storage created by the previous application version.

### Manual UI verification

- Launch the application with existing user data without clearing storage.
- Complete a practice session using both self-assessment options.
- Create, edit, and delete a user-defined question.
- Verify search and navigation from search results.
- Change language and theme, disable AI, and enable it again.
- Verify conversation creation, persistence, and deletion.
- Verify long messages, streaming generation, scrolling, cancellation, and retries.
- Verify vacancy-based question generation and preview.
- Export and restore a backup with and without chat history.
- Verify system navigation, keyboard interaction, Telegram Mini App integration, and responsive layouts.
- Compare primary screens before and after the migration in light and dark themes at narrow and wide viewport sizes.

## Acceptance Criteria

- All existing feature modules follow Clean Architecture.
- Business state management has been migrated to Cubit.
- The legacy `TrainingViewModel`, `ChatViewModel`, and `VacancyViewModel` classes have been removed.
- Domain has no dependencies on Flutter or concrete storage and network client implementations.
- Dependencies are registered through `get_it + injectable` and supplied through constructors.
- Cubit states are immutable and implemented using Freezed.
- Expected failures are handled through the typed `Result<T>` contract.
- Existing user data remains accessible without resetting or manually converting it.
- Import, export, and backup formats remain backward compatible.
- Existing user workflows, visual appearance, and supported platforms are preserved.
- Static analysis and all available automated tests pass.
- Architectural documentation reflects the actual project structure.
- New training modes are not implemented as part of this migration but can reuse the shared catalog and progress Domain contracts.
