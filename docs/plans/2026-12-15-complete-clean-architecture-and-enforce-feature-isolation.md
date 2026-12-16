# Complete Clean Architecture, Dependency Injection, and Feature Isolation in Devmate

<!-- plan-slug: complete-clean-architecture-and-enforce-feature-isolation -->

## Goal

Complete the architectural migration started in `docs/plans/2026-12-15-migrate-devmate-to-clean-architecture-and-cubit.md`.

Replace the remaining legacy dependency patterns with consistent constructor injection, automatically registered dependencies, strictly isolated feature modules, immutable snapshots, typed failure handling, and clearly defined ownership of application and screen state.

Preserve all existing user-facing functionality, visual appearance, navigation, AI capabilities, persisted data, and supported platforms.

The resulting architecture must allow individual features to evolve independently without depending on the internal implementation of another feature.

## Context

The previous migration established a feature-first directory structure, introduced Cubits and Freezed states, extracted repository interfaces, and removed the legacy ViewModels.

However, the implementation still contains significant architectural inconsistencies.

### Current findings

- Injectable generates registrations for only three datasources and one repository. None of the ten existing Cubits are registered through Injectable.
- Dependencies are constructed through a mixture of generated registrations, manual GetIt registrations, constructors in `bootstrap.dart`, router defaults, and screen initialization.
- Screens receive repositories solely to construct their Cubits.
- `CatalogCubit`, `TrainingCubit`, and `SettingsCubit` expose their repositories publicly.
- Catalog editing and several other business operations are performed directly by widgets.
- Feature modules import Data and Presentation implementations from other features.
- Chat and Chat History have circular implementation dependencies.
- AI Settings depends on Chat Data for connection testing.
- Backup depends on Chat History Data models and mappers.
- JSON serialization and storage-shaped maps appear in Domain contracts.
- The existing `Result<T>` and `AppFailure` infrastructure is not used by feature code.
- Raw exceptions can reach the Chat UI.
- Chat completion invokes `TrainingCubit` through a callback passed through the AI tool stack.
- `ChatCubit` combines configuration loading, session management, history persistence, streaming, retries, and catalog operations.
- Freezed states contain nested entities whose collections are not always immutable.
- Initial progress loading is not serialized with progress mutations.
- Architectural boundaries are documented but not enforced automatically.

### Existing dependencies

Retain the existing architecture and testing packages:

- `bloc`
- `flutter_bloc`
- `get_it`
- `injectable`
- `injectable_generator`
- `freezed`
- `freezed_annotation`
- `json_serializable`
- `build_runner`
- `bloc_test`
- `mocktail`

Reuse the existing infrastructure in:

- `lib/core/result/result.dart`
- `lib/core/errors/app_failure.dart`
- `lib/app/di/injection.dart`
- `lib/app/di/external_module.dart`
- `lib/app/di/injection.config.dart`

### Architectural decision: strict feature isolation

Feature modules may depend on other features exclusively through their public Domain contracts.

The application composition root is the only layer allowed to assemble implementations from multiple features.

```text
                    Application
                Router / Composition
                         │
                  BlocProvider
                         │
                       Screen
                         │
                       Cubit
                         │
               Domain Use Cases
                         │
              Repository Interfaces
                         ▲
                         │
             Repository Implementations
                         │
                    Datasources
                         │
                Storage / Network
```

Cross-feature communication:

```text
Home Presentation
        │
        ├── Catalog Domain
        └── Training Domain

Practice Presentation
        │
        ├── Practice Domain
        ├── Catalog Domain
        └── Training Domain

Chat Domain
        │
        ├── AI Settings Domain
        ├── Chat History Domain
        ├── Catalog Domain
        └── Training Domain
```

Neither direct imports nor indirect callbacks may be used to connect one feature's business logic to another feature's Presentation implementation.

## Scope

- Complete dependency registration through GetIt and Injectable.
- Constructor injection for Cubits, repositories, services, and use cases.
- Application-scoped and route-scoped dependency ownership.
- `BlocProvider`-based Cubit creation and disposal.
- Removal of repository forwarding through widgets and Cubits.
- Strict isolation between feature modules.
- Removal of circular feature dependencies.
- Separation of business operations from widgets and routing.
- Consistent typed failure handling.
- Removal of serialization concerns from Domain.
- Segregation of oversized repository interfaces.
- Simplification of Chat and AI configuration responsibilities.
- Deep immutability of published snapshots.
- Safe initialization and concurrent mutation handling.
- Automated architectural boundary checks.
- Updated architectural documentation.

## Out of Scope

- UI redesign or changes to established visual behavior.
- New training modes, weak-question review, or mock interviews.
- Changes to XP calculation or training rules.
- Changes to question catalog content.
- New AI providers or removal of existing providers.
- Changes to the backup version or persisted data schemas.
- Replacement of Sembast, SharedPreferences, secure storage, GoRouter, or the AI SDK.
- Replacement of the existing design system or localization framework.
- Changes to platform-specific dependency management, including iOS SPM.
- Introduction of additional state-management or dependency-injection frameworks.
- Mechanical creation of use cases that only forward trivial repository getters.

## Implementation Steps

### Task 1: Establish architectural and behavioral regression baselines

**Files:**
- Inspect: `pubspec.yaml`
- Inspect: `analysis_options.yaml`
- Inspect: `ARCHITECTURE.md`
- Inspect: `CONTRIBUTING.md`
- Inspect: `docs/adr/0007-feature-first-clean-architecture-and-cubit.md`
- Inspect: `.github/workflows/ci.yml`
- Inspect: `lib/app/`
- Inspect: `lib/features/`
- Inspect: `test/`
- Inspect: `integration_test/app_smoke_test.dart`

- [x] Run the existing analyzer and non-manual automated test suite (`flutter analyze` clean; 342 tests passed, 1 skipped).
- [x] Establish the current code generation baseline (`dart run build_runner build` produced 0 outputs).
- [x] Inventory existing feature imports, repository implementations, public repository getters, Cubit constructors, and manual dependency registrations.
- [x] Identify the existing interfaces, fakes, fixtures, and callers affected by the progress initialization change.
- [x] Trace application startup, saved language selection, catalog loading, progress loading, router creation, and Telegram host initialization.
- [x] Trace chat streaming, cancellation, retry, pending-message persistence, interrupted-message recovery, tool execution, and question completion.
- [x] Trace backup export, question import, merge, replacement, partial failure, and preference restoration.
- [x] Establish the existing automated behavior checks that must continue passing throughout the migration.
- [x] Keep subsequent tasks independently compilable by updating changed contracts and all affected callers together.

### Task 2: Eliminate the progress initialization race

**Files:**
- Modify: `lib/features/training/domain/repositories/progress_repository.dart`
- Modify: `lib/features/training/data/repositories/progress_repository_impl.dart`
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `test/features/training/training_cubit_test.dart`
- Modify: `test/features/backup/backup_repository_impl_test.dart`

- [x] Serialize initial progress loading and subsequent mutations through a consistent repository-level initialization barrier.
- [x] Ensure a progress write cannot overwrite previously persisted scores because initial loading has not completed.
- [x] Ensure a delayed initial load cannot replace a newer successfully persisted snapshot.
- [x] Preserve the requirement that the catalog is available before filtering restored progress against known question IDs.
- [x] Define retry behavior after a failed initial read without treating unread storage as an empty successfully loaded document.
- [x] Prevent failed initialization from allowing destructive writes based on an incomplete snapshot, including multi-store backup operations.
- [x] Preserve existing mutation ordering, duplicate-assessment protection, and persistence-before-publication behavior.
- [x] Cover delayed loading, failed loading, queued recording, backup restoration ordering, and retry after load failure with controlled test datasources.

### Task 3: Enforce immutable Domain entities and published snapshots

**Files:**
- Modify: `lib/features/catalog/domain/entities/interview_topic.dart`
- Modify: `lib/features/catalog/domain/entities/catalog_overrides.dart`
- Modify: `lib/features/catalog/data/models/catalog_payloads.dart`
- Modify: `lib/features/catalog/data/repositories/catalog_repository_impl.dart`
- Modify: `lib/features/catalog/data/datasources/question_catalog.dart` (generated)
- Modify: `lib/features/catalog/presentation/cubit/catalog_cubit.dart`
- Modify: `lib/features/training/domain/entities/training_progress.dart`
- Modify: `lib/features/chat/domain/entities/topic_draft.dart`
- Modify: `lib/features/chat_history/presentation/cubit/chat_history_cubit.dart`
- Modify: `lib/features/backup/domain/entities/backup_document.dart`
- Modify: `lib/features/search/domain/usecases/search_catalog.dart`
- Modify: `lib/features/search/presentation/cubit/search_state.dart` and generated state
- Modify: `lib/features/vacancy/presentation/cubit/vacancy_cubit.dart`
- Modify: `tools/generate_catalog.py`
- Modify: affected existing test fixtures and topic constructors in `test/`
- Modify: `test/features/catalog/catalog_cubit_test.dart`
- Modify: `test/features/chat_history/chat_history_cubit_test.dart`
- Modify: `test/ui/vacancy_view_model_test.dart`
- Create: `test/core/immutable_snapshots_test.dart`

- [x] Audit collections exposed through Domain entities, repository snapshots, and Freezed states.
- [x] Prevent callers from mutating published lists, maps, sets, and nested collections in the migrated entity and state paths.
- [x] Defensively copy externally supplied mutable collections at ownership boundaries.
- [x] Prevent mutation of an original input collection from changing an already published snapshot.
- [x] Preserve const question values and efficient immutable built-in catalog construction; use an immutable top-level list where defensive entity copies require non-const topic construction.
- [x] Preserve the current question and topic identity rules and catalog content.
- [x] Ensure repository mutations replace snapshots rather than modifying previously emitted objects.
- [x] Verify that Freezed state comparisons cannot be invalidated through the migrated collection producers.
- [x] Verify that catalog composition, progress calculation, search, chat drafts, and backup snapshots remain behaviorally equivalent.

### Task 4: Establish the shared typed failure policy and remove unsafe diagnostics

**Files:**
- Modify: `lib/core/result/result.dart`
- Modify: `lib/core/errors/app_failure.dart`
- Create: `lib/core/errors/failure_localization.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_state.dart`
- Modify: `lib/features/chat/presentation/screens/chat_screen.dart`
- Modify: `lib/features/ai_settings/domain/entities/llm_error_kind.dart`
- Modify: `lib/features/backup/presentation/screens/data_settings_screen.dart`
- Modify: `lib/l10n/app_en.arb`
- Modify: `lib/l10n/app_ru.arb`
- Modify: `test/core/result_test.dart`
- Modify: `test/features/chat/chat_cubit_test.dart`
- Modify: `test/ui/chat_screen_test.dart`

- [x] Retain the existing sealed `Result<T>` contract instead of introducing a competing result framework.
- [x] Define a consistent policy for expected storage, network, validation, configuration, cancellation, and partial-operation failures.
- [x] Extend the existing failure hierarchy only where the current codes cannot express a required business distinction.
- [x] Keep Flutter-dependent failure localization outside the pure failure and result definitions.
- [x] Define how feature-specific error details map to safe shared failures without losing required UI distinctions.
- [x] Preserve typed AI error categories and existing retry decisions.
- [x] Remove raw `error.toString()` values from Chat state and user-facing settings errors.
- [x] Remove direct rendering of internal exception messages from import and backup screens.
- [x] Prevent API keys, request headers, raw provider responses, storage exceptions, and sensitive diagnostics from entering user-visible failures.
- [x] Preserve unexpected programming errors as unexpected errors rather than silently classifying every exception as an expected failure.
- [x] Add or update English and Russian localization strings through standard Flutter localization.
- [x] Verify safe error rendering using simulated exceptions containing sensitive sentinel values.

### Task 5: Complete the dependency injection foundation

**Files:**
- Modify: `lib/app/di/injection.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/di/injection.config.dart` through code generation
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/features/catalog/data/datasources/user_topics_local_datasource.dart`
- Modify: `lib/features/catalog/data/repositories/catalog_repository_impl.dart`
- Modify: `lib/features/training/data/datasources/progress_local_datasource.dart`
- Modify: `lib/features/training/data/repositories/progress_repository_impl.dart`
- Modify: `lib/features/settings/data/datasources/preferences_local_datasource.dart`
- Modify: `lib/features/settings/data/repositories/preferences_repository_impl.dart`
- Modify: `lib/features/ai_settings/data/repositories/llm_settings_repository.dart`
- Modify: `lib/features/ai_settings/data/repositories/connection_tester_impl.dart`
- Modify: `lib/features/chat/data/repositories/chat_reply_parser_impl.dart`
- Modify: `lib/features/chat/data/repositories/chat_session_factory_impl.dart`
- Modify: `lib/features/chat_history/data/repositories/chat_history_access_impl.dart`
- Modify: `lib/features/chat_history/data/repositories/chat_history_repository.dart`
- Modify: `lib/features/backup/data/repositories/backup_codec_impl.dart`
- Create: `test/app/di/injection_test.dart`
- Create: `test/support/test_dependencies.dart`

- [x] Replace manual registrations of application-owned Data implementations with Injectable-generated registrations.
- [x] Register repository implementations against their Domain interfaces.
- [x] Register shared datasources, repositories, and stateless infrastructure with appropriate singleton lifetimes.
- [x] Use Injectable modules for external dependencies and infrastructure that cannot be annotated directly.
- [x] Keep GetIt and Injectable imports out of Domain entities, repository interfaces, and use cases.
- [x] Register pure Domain use cases through composition modules where dependency construction is required.
- [x] Separate runtime configuration from dependency registration, including the saved catalog language required when selecting built-in topics.
- [x] Preserve startup ordering without introducing duplicate catalog or progress repository instances.
- [x] Make test dependency configuration independent of production defaults and real platform services.
- [x] Support isolated GetIt instances or deterministic container reset between application-level tests.
- [x] Define ownership and cleanup for registered resources with subscriptions, database connections, clients, and controllers.
- [x] Remove manual registrations superseded by generated registrations in the same task.
- [x] Regenerate Injectable configuration and verify that each registered Domain contract resolves to the intended implementation.

### Task 6: Replace storage-shaped settings contracts with typed preferences

**Files:**
- Modify: `lib/features/settings/domain/entities/app_preferences.dart`
- Modify: `lib/features/settings/domain/repositories/preferences_repository.dart`
- Modify: `lib/features/settings/data/datasources/preferences_local_datasource.dart`
- Modify: `lib/features/settings/data/repositories/preferences_repository_impl.dart`
- Modify: `lib/features/settings/presentation/cubit/settings_cubit.dart`
- Modify: `lib/features/settings/presentation/cubit/settings_state.dart`
- Modify: `lib/features/settings/presentation/screens/settings_screen.dart`
- Modify: `lib/features/backup/domain/entities/backup_document.dart`
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `lib/features/backup/data/repositories/backup_codec_impl.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/app.dart`
- Modify: `lib/app/router.dart`
- Modify: `test/data/app_preferences_test.dart`
- Modify: `test/ui/settings_screen_test.dart`
- Modify: `test/features/backup/backup_repository_impl_test.dart`
- Create: `test/features/settings/settings_cubit_test.dart`

- [x] Replace `Map<String, dynamic>` preference backup contracts with typed immutable Domain values.
- [x] Preserve the distinction between absent preferences, explicitly restored preferences, and existing fallback behavior.
- [x] Return `Result<T>` from fallible preference loading, saving, and restoration operations.
- [x] Keep storage key names, persisted values, language codes, and theme codes in Data.
- [x] Introduce a shared observable preferences snapshot so successful restore operations reach all consumers without a callback to `SettingsCubit`.
- [x] Preserve immediate application of theme, language, and AI availability changes.
- [x] Preserve independent fallback behavior when an individual saved preference cannot be loaded.
- [x] Represent persistence failures explicitly without falsely reporting successful persistence.
- [x] Update backup coordination and serialization to consume the typed preferences contract.
- [x] Remove the need to access `SettingsCubit.repository` when constructing backup dependencies.
- [x] Remove the public repository getter from `SettingsCubit`.
- [x] Preserve Telegram host theme precedence and existing locale behavior.

### Task 7: Separate catalog read, editing, and transfer responsibilities

**Files:**
- Modify: `lib/features/catalog/domain/repositories/catalog_repository.dart`
- Create: `lib/features/catalog/domain/repositories/catalog_reader.dart`
- Create: `lib/features/catalog/domain/repositories/catalog_editor.dart`
- Create: `lib/features/catalog/domain/repositories/catalog_transfer.dart`
- Create: `lib/features/catalog/domain/entities/catalog_snapshot.dart`
- Create: `lib/features/catalog/domain/entities/catalog_import.dart`
- Create: `lib/features/catalog/domain/repositories/catalog_codec.dart`
- Create: `lib/features/catalog/data/repositories/catalog_codec_impl.dart`
- Modify: `lib/features/catalog/data/models/catalog_payloads.dart`
- Modify: `lib/features/catalog/data/models/user_topic_models.dart`
- Modify: `lib/features/catalog/data/repositories/catalog_repository_impl.dart`
- Modify: `lib/features/catalog/presentation/cubit/catalog_cubit.dart`
- Modify: `lib/features/catalog/presentation/screens/edit_topic_screen.dart`
- Modify: `lib/features/home/presentation/widgets/new_topic_form.dart`
- Modify: `lib/features/search/presentation/cubit/search_cubit.dart`
- Modify: `lib/features/training/data/repositories/progress_repository_impl.dart`
- Modify: `lib/features/chat/domain/repositories/chat_session_factory.dart`
- Modify: `lib/features/chat/data/datasources/chat_tools.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Modify: `lib/features/vacancy/presentation/cubit/vacancy_cubit.dart`
- Modify: `lib/features/backup/domain/entities/backup_document.dart`
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `lib/features/backup/data/repositories/backup_codec_impl.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/router.dart`
- Modify: `test/data/topic_catalog_test.dart`
- Modify: `test/data/catalog_search_test.dart`
- Modify: affected catalog repository fakes and callers in `test/`

- [x] Define narrow contracts for catalog queries, mutations, and snapshot transfer.
- [x] Keep a single authoritative catalog repository implementation shared by all contracts.
- [x] Bind narrow interfaces to the same repository instance through the application composition module.
- [x] Replace JSON-oriented catalog repository methods with typed snapshot, import, restore, and merge operations.
- [x] Keep JSON parsing, serialization, DTOs, version fields, and malformed-document handling inside Data implementations.
- [x] Preserve separate validation rules for question import and complete backup restoration.
- [x] Preserve fresh ID generation for question imports and original ID preservation for backup replacement.
- [x] Preserve empty-catalog backup restoration, duplicate-ID rejection, title conflict handling, overrides, and extra questions.
- [x] Return typed results for fallible catalog loading and mutation operations.
- [x] Preserve serialized mutations, persistence-before-publication, and observable catalog updates.
- [x] Expose immutable catalog snapshots through the read contract.
- [x] Update all existing callers and test doubles to consume the smallest applicable contract.
- [x] Ensure search and progress consumers cannot invoke catalog editing or destructive transfer operations through their injected interfaces.
- [x] Update backup coordination and encoding to use typed catalog snapshots without changing the existing backup envelope.
- [x] Keep generated catalog content unchanged.

### Task 8: Complete typed training operations and remove indirect Cubit dependencies

**Files:**
- Modify: `lib/features/training/domain/repositories/progress_repository.dart`
- Modify: `lib/features/training/domain/usecases/record_answer.dart`
- Modify: `lib/features/training/domain/usecases/reset_progress.dart`
- Modify: `lib/features/training/domain/usecases/restore_progress.dart`
- Modify: `lib/features/training/data/repositories/progress_repository_impl.dart`
- Modify: `lib/features/training/presentation/cubit/training_cubit.dart`
- Modify: `lib/features/training/presentation/cubit/training_state.dart`
- Modify: `lib/features/practice/presentation/cubit/practice_cubit.dart`
- Modify: `lib/features/practice/presentation/cubit/practice_state.dart`
- Modify: `lib/features/chat/domain/repositories/chat_session_factory.dart`
- Modify: `lib/features/chat/data/repositories/chat_session_factory_impl.dart`
- Modify: `lib/features/chat/data/datasources/chat_tools.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Modify: `lib/features/chat/presentation/screens/chat_screen.dart`
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `test/features/training/training_cubit_test.dart`
- Modify: `test/features/practice/practice_cubit_test.dart`
- Modify: `test/data/chat_tools_test.dart`
- Modify: `test/ui/practice_discuss_test.dart`

- [x] Replace ambiguous progress mutation failures represented by `false` or thrown exceptions with explicit typed results.
- [x] Distinguish rejected duplicate actions, deleted questions, unavailable progress, and persistence failures.
- [x] Preserve the existing XP rules and question eligibility checks.
- [x] Route answer recording for practice and AI completion through the same authoritative Domain operation and progress repository.
- [x] Remove the `completeQuestion` callback that currently invokes `TrainingCubit.record` from the AI tool stack.
- [x] Pass the permitted question identity and a narrow Domain completion capability to the AI tool implementation.
- [x] Preserve the requirement that AI completion is available only in the appropriate question-discussion context.
- [x] Prevent AI tools from completing unrelated or deleted questions.
- [x] Ensure progress updates are observed through the shared repository rather than direct Cubit notifications.
- [x] Update practice completion handling so unsuccessful saves never advance the session.
- [x] Update backup progress restoration and reset callers to handle typed failures.
- [x] Preserve cancellation, duplicate-submission protection, and durable-write ordering.

### Task 9: Eliminate circular dependencies between Chat and Chat History

**Files:**
- Move: `lib/features/chat/domain/entities/chat_message.dart` → `lib/features/chat_history/domain/entities/chat_message.dart`
- Modify: `lib/features/chat_history/domain/entities/chat_archive.dart`
- Modify: `lib/features/chat_history/domain/entities/chat_summary.dart`
- Modify: `lib/features/chat_history/domain/repositories/chat_history_access.dart`
- Modify: `lib/features/chat_history/data/repositories/chat_history_repository.dart`
- Modify: `lib/features/chat_history/data/repositories/chat_history_access_impl.dart`
- Modify: `lib/features/chat_history/data/mappers/chat_message_mapper.dart`
- Modify: `lib/features/chat_history/presentation/cubit/chat_history_cubit.dart`
- Modify: `lib/features/chat_history/presentation/cubit/chat_history_state.dart`
- Modify: `lib/features/chat_history/presentation/screens/chat_history_screen.dart`
- Modify: `lib/features/chat/domain/repositories/chat_session.dart`
- Modify: `lib/features/chat/domain/repositories/chat_session_factory.dart`
- Modify: `lib/features/chat/data/datasources/llm_chat_provider.dart`
- Modify: `lib/features/chat/data/repositories/chat_session_factory_impl.dart`
- Modify: `lib/features/chat/data/repositories/provider_chat_session.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_state.dart`
- Modify: `lib/features/chat/presentation/screens/chat_screen.dart`
- Modify: `lib/features/backup/data/datasources/data_transfer.dart`
- Modify: `lib/features/backup/data/repositories/backup_codec_impl.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/app.dart`
- Modify: `lib/app/router.dart`
- Modify: `test/data/chat_history_repository_test.dart`
- Modify: `test/features/chat_history/chat_history_access_impl_test.dart`
- Modify: `test/features/chat_history/chat_history_cubit_test.dart`
- Modify: `test/features/chat/provider_chat_session_test.dart`
- Modify: affected chat message imports in `test/` and `integration_test/`

- [x] Establish a single immutable Domain message representation shared by current chat sessions and persisted history.
- [x] Place the shared message contract in Chat History Domain so Chat History no longer depends on Chat.
- [x] Restrict mutable provider-specific message objects to Chat Data.
- [x] Move provider-to-Domain message conversion into Chat Data.
- [x] Remove `toLegacyMessage` and cross-feature mapper imports once their callers use the appropriate Domain objects.
- [x] Make Chat History persistence operate on its own Domain messages and internal storage mapping rather than LLM provider objects.
- [x] Consolidate the existing concrete repository and compatibility adapter where the adapter no longer provides a distinct responsibility.
- [x] Preserve Sembast database names, stores, record shapes, timestamps, role encoding, ordering, and existing conversations.
- [x] Return typed results from fallible history operations while retaining meaningful nullable values for genuinely absent conversations.
- [x] Preserve pending-message persistence and conditional interrupted-message replacement.
- [x] Preserve the distinction between missing chat history and an explicitly empty chat archive.
- [x] Update backup conversion to use Domain snapshots rather than removed legacy message types.
- [x] Update Chat, Chat History, application composition, and all test callers atomically.
- [x] Verify there is no remaining dependency from Chat History to Chat or between their Data implementations.

### Task 10: Decouple AI configuration and connection testing from Chat internals

**Files:**
- Modify: `lib/features/ai_settings/domain/entities/llm_settings.dart`
- Create: `lib/features/ai_settings/domain/entities/search_configuration.dart`
- Modify: `lib/features/ai_settings/domain/repositories/ai_settings_repository.dart`
- Modify: `lib/features/ai_settings/domain/repositories/connection_tester.dart`
- Modify: `lib/features/ai_settings/data/repositories/llm_settings_repository.dart`
- Move: `lib/features/ai_settings/data/repositories/connection_tester_impl.dart` → `lib/features/chat/data/repositories/connection_tester_impl.dart`
- Modify: `lib/features/ai_settings/presentation/cubit/ai_settings_cubit.dart`
- Modify: `lib/features/ai_settings/presentation/cubit/ai_settings_state.dart`
- Modify: `lib/features/ai_settings/presentation/screens/ai_settings_screen.dart`
- Modify: `lib/features/chat/domain/repositories/chat_session_factory.dart`
- Modify: `lib/features/chat/data/repositories/chat_session_factory_impl.dart`
- Modify: `lib/features/chat/data/datasources/chat_tools.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Modify: `lib/features/vacancy/presentation/cubit/vacancy_cubit.dart`
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/app.dart`
- Modify: `lib/app/router.dart`
- Modify: `test/data/llm_settings_test.dart`
- Modify: `test/data/build_defaults_test.dart`
- Modify: `test/features/ai_settings/ai_settings_cubit_test.dart`
- Modify: `test/data/chat_tools_test.dart`

- [x] Introduce a typed search-provider identifier and a single search configuration contract.
- [x] Replace provider-specific key-loading and key-saving methods in public interfaces with typed provider operations or a typed configuration snapshot.
- [x] Keep Exa, Brave, and Tavily storage key mapping and default-value resolution in Data.
- [x] Preserve existing build-time configuration defaults and secure-storage precedence.
- [x] Preserve independently stored credentials when switching providers.
- [x] Remove the requirement for ChatCubit to know each supported search provider and load each key separately.
- [x] Keep connection testing defined by the AI Settings Domain interface.
- [x] Place the implementation that uses Chat-specific provider and tool internals alongside those implementations in Chat Data.
- [x] Remove all AI Settings imports of Chat Data.
- [x] Use typed results for configuration reads, writes, clearing, and connection testing.
- [x] Preserve safe HTTP status reporting, authentication failure distinctions, provider-specific behavior, and cancellation.
- [x] Prevent credentials from entering Cubit states, generated string representations, backups, logs, or failure messages.
- [x] Verify all existing search providers still support configuration, connection testing, persistence, and tool execution.

### Task 11: Complete typed backup coordination and remove storage implementation dependencies

**Files:**
- Modify: `lib/features/backup/domain/entities/backup_document.dart`
- Modify: `lib/features/backup/domain/repositories/backup_codec.dart`
- Modify: `lib/features/backup/domain/repositories/backup_repository.dart`
- Modify: `lib/features/backup/domain/usecases/backup_coordinator.dart`
- Modify: `lib/features/backup/data/datasources/data_transfer.dart`
- Modify: `lib/features/backup/data/repositories/backup_codec_impl.dart`
- Modify: `lib/features/backup/data/datasources/transfer_defaults.dart`
- Modify: `lib/features/backup/presentation/cubit/backup_cubit.dart`
- Modify: `lib/features/backup/presentation/cubit/backup_state.dart`
- Modify: `lib/features/backup/presentation/screens/data_settings_screen.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/router.dart`
- Modify: `test/data/data_transfer_test.dart`
- Modify: `test/data/transfer_defaults_test.dart`
- Modify: `test/features/backup/backup_repository_impl_test.dart`
- Create: `test/features/backup/backup_cubit_test.dart`

- [x] Remove remaining Chat History Data imports from Backup Data.
- [x] Serialize and deserialize backup archives through typed Domain snapshots and backup-owned mapping.
- [x] Remove raw catalog JSON payloads, untyped preference maps, and storage-shaped AI settings from `BackupDocument`.
- [x] Represent exported AI configuration using only permitted non-secret values.
- [x] Keep the existing `devmate-backup` version 1 envelope and question export format entirely compatible.
- [x] Keep reference IDs intact when restoring complete backups.
- [x] Return typed results for parsing, validation, importing, exporting, merging, resetting, and restoring.
- [x] Preserve the existing sequential restore semantics and distinguish partial restoration from validation failure.
- [x] Preserve merge behavior, including the existing treatment of preferences, AI configuration, and chat history.
- [x] Move restore coordination and operation outcome handling out of the screen.
- [x] Remove `onPreferencesRestored` callbacks and rely on the shared preference snapshot established earlier.
- [x] Replace the generic public `BackupCubit.run` business-operation wrapper with explicit commands and observable operation state.
- [x] Keep file selection, platform sharing, clipboard access, dialogs, confirmations, and navigation in the appropriate UI or platform adapters.
- [x] Ensure overlapping destructive operations cannot run concurrently.
- [x] Verify existing backup fixtures remain readable and exported data excludes all credentials.

### Task 12: Simplify ChatCubit and model chat scenarios explicitly

**Files:**
- Create: `lib/features/chat/domain/entities/chat_context.dart`
- Create: `lib/features/chat/domain/usecases/initialize_chat_session.dart`
- Create: `lib/features/chat/domain/usecases/send_chat_message.dart`
- Create: `lib/features/chat/domain/usecases/apply_chat_draft.dart`
- Modify: `lib/features/chat/domain/repositories/chat_session.dart`
- Modify: `lib/features/chat/domain/repositories/chat_session_factory.dart`
- Modify: `lib/features/chat/domain/repositories/chat_reply_parser.dart`
- Modify: `lib/features/chat/data/repositories/chat_session_factory_impl.dart`
- Modify: `lib/features/chat/data/repositories/provider_chat_session.dart`
- Modify: `lib/features/chat/data/repositories/chat_reply_parser_impl.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_state.dart`
- Modify: `lib/features/chat/presentation/screens/chat_screen.dart`
- Modify: `lib/features/vacancy/domain/usecases/generate_vacancy_questions.dart`
- Modify: `lib/features/vacancy/presentation/cubit/vacancy_cubit.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/router.dart`
- Modify: `test/features/chat/chat_cubit_test.dart`
- Modify: `test/features/chat/provider_chat_session_test.dart`
- Modify: `test/ui/chat_view_model_test.dart`
- Modify: `test/ui/chat_screen_test.dart`
- Modify: `test/data/llm_chat_provider_cancel_test.dart`
- Modify: `test/data/llm_tool_loop_test.dart`

- [x] Replace combinations of optional chat constructor parameters with an explicit sealed chat-context model.
- [x] Represent free conversation, topic discussion, question discussion, new-topic creation, topic extension, and question editing as distinct supported contexts.
- [x] Preserve the existing capabilities and restrictions of each context.
- [x] Keep localized system prompts and user-facing text outside Domain.
- [x] Extract settings resolution, optional history loading, and session initialization from `ChatCubit`.
- [x] Extract pending-message persistence, message sending, retry, final persistence, and interruption handling into a cohesive Domain operation.
- [x] Extract catalog draft application and answer replacement into a dedicated operation using narrow catalog contracts.
- [x] Keep `ChatCubit` responsible for Presentation state transitions, user intents, and the lifetime of its active session.
- [x] Preserve live streaming updates without converting token streams into buffered responses.
- [x] Use typed operation failures and typed session events without wrapping individual streamed tokens unnecessarily.
- [x] Preserve the distinction between history read failure, missing conversation, invalid configuration, interrupted generation, provider failure, and persistence failure.
- [x] Preserve deferred settings reload during generation and prevent stale asynchronous completions from replacing newer sessions.
- [x] Preserve draft previews, tool proposals, answer replacement, and cancellation.
- [x] Remove obsolete ViewModel terminology and redundant state-forwarding getters where screens can consume immutable state directly.
- [x] Update Vacancy generation to the revised session contracts without granting it unrelated chat capabilities.
- [x] Verify cancellation and disposal close subscriptions, active sessions, and provider resources exactly once.

### Task 13: Migrate catalog editing to a dedicated route-scoped Cubit

**Files:**
- Create: `lib/features/catalog/presentation/cubit/edit_topic_cubit.dart`
- Create: `lib/features/catalog/presentation/cubit/edit_topic_state.dart`
- Modify: `lib/features/catalog/presentation/cubit/catalog_cubit.dart`
- Modify: `lib/features/catalog/presentation/cubit/catalog_state.dart`
- Modify: `lib/features/catalog/presentation/screens/edit_topic_screen.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `test/ui/edit_topic_screen_test.dart`
- Modify: `test/features/catalog/catalog_cubit_test.dart`
- Create: `test/features/catalog/edit_topic_cubit_test.dart`

- [x] Introduce an injected, route-scoped `EditTopicCubit` initialized with the topic identifier.
- [x] Subscribe to the shared catalog read contract and derive the current topic from the immutable snapshot.
- [x] Move topic metadata updates, question creation, question editing, and deletion into Cubit commands.
- [x] Handle duplicate operations, validation failures, missing topics, and persistence failures through explicit state.
- [x] Preserve unsaved form input when an operation fails.
- [x] Keep text controllers, dialogs, confirmations, focus management, navigation, and haptics in the screen.
- [x] Remove direct repository reads and writes from `EditTopicScreen`.
- [x] Create the Cubit through a route-level `BlocProvider` and generated dependency registration.
- [x] Verify edits originating from other consumers remain observable without recreating the editor.
- [x] Verify failure and cancellation do not incorrectly report successful changes.

### Task 14: Isolate Home and topic presentation from foreign Cubits

**Files:**
- Create: `lib/features/home/presentation/cubit/home_cubit.dart`
- Create: `lib/features/home/presentation/cubit/home_state.dart`
- Modify: `lib/features/home/presentation/screens/home_screen.dart`
- Modify: `lib/features/home/presentation/widgets/new_topic_form.dart`
- Modify: `lib/features/home/presentation/widgets/topic_tiles.dart`
- Modify: `lib/features/home/presentation/widgets/home_cards.dart`
- Move: `lib/features/catalog/presentation/widgets/topic_icon.dart` → `lib/core/widgets/topic_icon.dart`
- Move: `lib/features/catalog/presentation/screens/topic_screen.dart` → `lib/features/training/presentation/screens/topic_screen.dart`
- Create: `lib/features/training/presentation/cubit/topic_cubit.dart`
- Create: `lib/features/training/presentation/cubit/topic_state.dart`
- Modify: `lib/features/practice/domain/usecases/select_next_question.dart`
- Modify: `lib/features/training/presentation/cubit/training_cubit.dart`
- Modify: `lib/features/catalog/presentation/cubit/catalog_cubit.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `test/widget_test.dart`
- Modify: `test/visual_test.dart`
- Modify: `test/ui/topic_screen_test.dart`
- Modify: `test/ui/swipe_back_test.dart`
- Create: `test/features/home/home_cubit_test.dart`
- Create: `test/features/training/topic_cubit_test.dart`

- [x] Give Home its own immutable state derived from shared catalog and progress Domain contracts.
- [x] Replace Home imports of `CatalogCubit`, `TrainingCubit`, and foreign Presentation states.
- [x] Preserve catalog loading, progress loading, progress retry, progress summaries, and next-question selection.
- [x] Move new-topic creation out of `NewTopicForm` into Home business commands.
- [x] Keep the new-topic form responsible only for input, validation presentation, and dialog behavior.
- [x] Move the reusable topic icon into feature-independent shared UI without introducing Core dependencies on feature implementations.
- [x] Place the progress-oriented topic screen in Training so the Catalog feature does not introduce a dependency back to Training.
- [x] Give the topic screen its own Cubit consuming Catalog Domain and Training Domain contracts.
- [x] Preserve topic lookup, progress display, question status, progress reset, navigation, and catalog refresh after editing.
- [x] Preserve all current topic URLs and route names despite the source file move.
- [x] Ensure both Home and Topic react to progress changes made by practice, AI completion, backup restoration, and resets.
- [x] Cancel repository subscriptions when route-scoped Cubits are closed.
- [x] Avoid maintaining a second mutable catalog or progress store inside Presentation.

### Task 15: Isolate Practice, Search, and Vacancy presentation

**Files:**
- Modify: `lib/features/practice/presentation/cubit/practice_cubit.dart`
- Modify: `lib/features/practice/presentation/cubit/practice_state.dart`
- Modify: `lib/features/practice/presentation/screens/practice_screen.dart`
- Modify: `lib/features/search/presentation/cubit/search_cubit.dart`
- Modify: `lib/features/search/presentation/cubit/search_state.dart`
- Modify: `lib/features/search/presentation/screens/search_screen.dart`
- Modify: `lib/features/vacancy/domain/usecases/generate_vacancy_questions.dart`
- Modify: `lib/features/vacancy/presentation/cubit/vacancy_cubit.dart`
- Modify: `lib/features/vacancy/presentation/cubit/vacancy_state.dart`
- Modify: `lib/features/vacancy/presentation/screens/vacancy_screen.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `test/features/practice/practice_cubit_test.dart`
- Modify: `test/features/search/search_cubit_test.dart`
- Modify: `test/ui/practice_discuss_test.dart`
- Modify: `test/ui/vacancy_screen_test.dart`
- Modify: `test/ui/vacancy_view_model_test.dart`

- [x] Remove `TrainingCubit` and `TrainingState` imports from Practice.
- [x] Derive practice question scores and AI discussion completion from the shared progress Domain contract.
- [x] Preserve completion only when the relevant question has actually reached the required score.
- [x] Preserve the current assessment, comparison, rewrite, next-question, and completion behavior.
- [x] Inject SearchCubit with the catalog read contract rather than passing a repository through `SearchScreen`.
- [x] Preserve search result ordering, catalog refresh behavior, and navigation.
- [x] Remove `CatalogCubit` and `CatalogState` imports from Vacancy.
- [x] Expose selectable topics and catalog changes through Vacancy state.
- [x] Inject narrow catalog read and edit contracts into Vacancy operations.
- [x] Replace ambiguous generation and save failures with typed outcomes.
- [x] Preserve generation cancellation, stale-generation suppression, draft preview editing, topic creation, and appending questions.
- [x] Remove public repository fields used as shortcuts to business operations.
- [x] Create route-scoped Cubits through registered factories with runtime parameters where needed.
- [x] Verify no Practice, Search, or Vacancy screen depends on another feature's Presentation implementation.

### Task 16: Complete BlocProvider-based screen composition

**Files:**
- Modify: `lib/app/app.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/app/di/injection.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/features/settings/presentation/cubit/settings_cubit.dart`
- Modify: `lib/features/settings/presentation/screens/settings_screen.dart`
- Modify: `lib/features/ai_settings/presentation/cubit/ai_settings_cubit.dart`
- Modify: `lib/features/ai_settings/presentation/screens/ai_settings_screen.dart`
- Modify: `lib/features/backup/presentation/cubit/backup_cubit.dart`
- Modify: `lib/features/backup/presentation/screens/data_settings_screen.dart`
- Modify: `lib/features/chat/presentation/cubit/chat_cubit.dart`
- Modify: `lib/features/chat/presentation/screens/chat_screen.dart`
- Modify: `lib/features/chat_history/presentation/cubit/chat_history_cubit.dart`
- Modify: `lib/features/chat_history/presentation/screens/chat_history_screen.dart`
- Modify: remaining feature Cubits and screens using manual construction
- Modify: `test/support/test_dependencies.dart`
- Modify: `test/app/di/injection_test.dart`
- Modify: affected screen tests in `test/ui/`
- Modify: `test/widget_test.dart`
- Modify: `test/visual_test.dart`
- Modify: `integration_test/app_smoke_test.dart`

- [x] Register all remaining application-owned Cubits through Injectable with explicit lifetimes.
- [x] Register route-scoped Cubits as factories rather than singletons.
- [x] Use typed runtime argument objects or supported Injectable factory parameters for chat contexts, topic IDs, and practice session parameters.
- [x] Keep runtime argument objects free of repositories, container references, and Cubit instances.
- [x] Provide application-scoped Cubits through existing-instance providers with a single documented owner.
- [x] Provide route-scoped Cubits through `BlocProvider(create: ...)` so the provider owns disposal.
- [x] Remove manual Cubit construction, `late final` Cubit ownership, and corresponding manual `close()` calls from screens migrated to provider ownership.
- [x] Replace widget-level repository forwarding with `context.read`, `BlocBuilder`, `BlocSelector`, and `BlocListener` as appropriate.
- [x] Keep navigation and one-time UI side effects outside state builders.
- [x] Retain `StatefulWidget` only where local controllers, focus, scrolling, animation, or other transient UI state require it.
- [x] Ensure modal dialogs receive the existing appropriate Cubit without accidentally creating a duplicate instance.
- [x] Remove all remaining public repository getters from Cubits.
- [x] Remove obsolete application-scoped Catalog or Training observer Cubits if they no longer own a required Presentation responsibility; transfer necessary startup and retry behavior to the relevant repository and feature Cubits in the same change.
- [x] Verify theme, locale, and AI availability changes do not recreate route-scoped Cubits or erase active screen state.
- [x] Verify test fixtures create dependencies explicitly without relying on production fallback constructors.

### Task 17: Reduce the application router and composition root to their intended responsibilities

**Files:**
- Modify: `lib/main.dart`
- Modify: `lib/app/app.dart`
- Modify: `lib/app/bootstrap.dart`
- Modify: `lib/app/router.dart`
- Modify: `lib/app/di/injection.dart`
- Modify: `lib/app/di/external_module.dart`
- Modify: `lib/app/di/injection.config.dart` through code generation
- Create: `lib/features/chat/presentation/chat_route_content.dart`
- Modify: `lib/features/chat/domain/entities/chat_context.dart`
- Modify: `lib/features/chat/presentation/screens/chat_screen.dart`
- Modify: `lib/core/platform/app_environment.dart` only if ownership changes require it
- Modify: `test/app/di/injection_test.dart`
- Modify: `test/support/test_dependencies.dart`
- Modify: `test/widget_test.dart`
- Modify: `test/ui/swipe_back_test.dart`
- Modify: `test/ui/chat_screen_test.dart`
- Modify: `test/ui/settings_screen_test.dart`
- Modify: `integration_test/app_smoke_test.dart`

- [x] Remove concrete Data implementation defaults from `DevmateApp` and `createRouter`.
- [x] Remove hidden construction of `ChatHistoryRepository`, `PreferencesLocalDatasource`, `PreferencesRepositoryImpl`, and fallback settings Cubits.
- [x] Remove the long chain of repository, codec, parser, tester, and session-factory constructor parameters.
- [x] Resolve dependencies only at application composition boundaries.
- [x] Move localized chat prompt, introduction, title, suggestion, and draft-content construction into Chat Presentation.
- [x] Keep route parsing, parameter validation, not-found handling, transitions, navigation, and provider composition in the router.
- [x] Remove business callbacks, backup coordination, storage adapters, and manual repository construction from route definitions.
- [x] Ensure the application composition root creates a single router and attaches the host environment exactly once.
- [x] Preserve existing startup order, catalog-language selection, host initialization, and Telegram `ready()` behavior.
- [x] Preserve the existing route paths, nested navigation, deep links, browser URL behavior, back gestures, and unknown-route responses.
- [x] Ensure root theme and locale rebuilds reuse the existing router and active route state.
- [x] Remove remaining manual registrations that duplicate Injectable-generated dependencies.
- [x] Verify container initialization, application teardown, test isolation, and resource disposal without double-closing shared dependencies.

- [x] Fix the widget-test teardown hang in all ten app scenarios. `addTearDown` stalled at `CatalogRepositoryImpl._pendingMutation` during container reset. `testAppWidgets` now unmounts the tree and completes cleanup inside the widget-test callback, driving both virtual time and real events with a bounded reset. See `CONTRIBUTING.md` → App widget tests.

**Follow-up validation:** `flutter analyze --no-pub` and `git diff --check` passed. Two full offline runs excluding `test/manual/` completed in 32 s and 31 s; `--coverage` completed in 46 s and wrote the LCOV report. Each run passed 406 tests with one skip.

### Task 18: Enforce architectural boundaries automatically

**Files:**
- Create: `tools/check_architecture.dart`
- Create: `test/architecture/architecture_rules_test.dart`
- Modify: `pubspec.yaml` only if a direct analyzer development dependency is needed
- Modify: `pubspec.lock` only if dependencies change
- Modify: `.github/workflows/ci.yml`
- Modify: `analysis_options.yaml` only if required

- [x] Implement a deterministic architecture checker using Dart import and export directives with resolved project-relative paths.
- [x] Handle relative imports, package imports, exports, conditional imports, and conditional exports.
- [x] Exclude generated implementation files from handwritten-code rules without allowing handwritten barrel files to hide prohibited dependencies.
- [x] Reject Flutter, Bloc, GetIt, Injectable, storage plugins, HTTP clients, serialization libraries, and platform implementation dependencies in Domain.
- [x] Reject Domain dependencies on Data, Presentation, application composition, and Flutter-dependent Core utilities.
- [x] Reject Presentation imports of concrete Data implementations.
- [x] Reject Data imports of Presentation.
- [x] Reject cross-feature imports targeting anything other than public Domain contracts.
- [x] Reject feature dependency cycles, including cycles introduced through Domain contracts.
- [x] Reject Core dependencies on feature implementations.
- [x] Reject GetIt service-location access outside the approved application composition boundary.
- [x] Detect public repository forwarding from Cubits and direct repository dependencies in screen and widget constructors.
- [x] Detect direct Cubit-to-Cubit dependencies and manual screen-level Cubit construction.
- [x] Keep exceptions minimal, explicit, documented, and limited to legitimate composition or generated-code boundaries.
- [x] Add representative passing and failing architecture fixtures so the checker itself is covered.
- [x] Report offending source paths, line numbers, dependency targets, and violated rules.
- [x] Add the architecture command to CI without removing existing formatting, analysis, generation, localization, catalog, coverage, or browser checks.
- [x] Verify an intentionally invalid fixture is rejected while the production dependency graph passes.

### Task 19: Align documentation and complete compatibility verification

**Files:**
- Modify: `ARCHITECTURE.md`
- Modify: `CONTRIBUTING.md`
- Modify: `README.md`
- Modify: `docs/adr/0007-feature-first-clean-architecture-and-cubit.md`
- Modify: `docs/adr/README.md`
- Modify: `test/widget_test.dart`
- Modify: `test/visual_test.dart`
- Modify: `integration_test/app_smoke_test.dart`
- Modify: affected existing regression tests and fixtures
- Modify: generated Dart files through their corresponding generators

- [x] Document strict feature isolation and the permitted dependency directions.
- [x] Document the distinction between application-scoped dependencies, shared repositories, and route-scoped Cubits.
- [x] Document the standard pattern for registering and consuming a new Cubit through Injectable and `BlocProvider`.
- [x] Document runtime factory parameters, container boundaries, and resource ownership.
- [x] Document narrow repository interfaces, immutable snapshots, typed operation results, and localized failure handling.
- [x] Document when a dedicated use case is warranted and when direct use of a Domain contract is sufficient.
- [x] Document the architecture checker and local validation commands.
- [x] Remove obsolete references to legacy ViewModels, compatibility adapters, manual repository forwarding, and superseded ownership rules.
- [x] Ensure documentation reflects the final source tree rather than intermediate migration arrangements.
- [x] Regenerate all affected Injectable, Freezed, JSON serialization, and localization outputs.
- [x] Verify deterministic generation and absence of unexpected generated files.
- [x] Run the complete non-manual automated suite and existing browser-specific scenario.
- [x] Verify existing persisted-data fixtures, backup compatibility, navigation, and supported user workflows.
- [x] Record unavailable device, browser, or platform checks separately without treating them as passed.

## Validation

### Validation after each task

Run the applicable checks after every implementation task:

```bash
dart format --output=none --set-exit-if-changed lib test tools integration_test
flutter analyze
```

When generated declarations change:

```bash
dart run build_runner build
```

When localization changes:

```bash
flutter gen-l10n
```

Run the affected existing tests and newly added regression tests.

After the architecture checker is introduced:

```bash
dart run tools/check_architecture.dart
```

Every task must leave the project compilable, with compatible interfaces, updated callers, valid generated code, and passing applicable tests.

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

### Architectural validation

Verify automatically that:

- Feature code accesses other features exclusively through Domain.
- The feature dependency graph is acyclic.
- Domain has no Flutter, DI, serialization, storage, network-client, or Presentation dependencies.
- Presentation does not import concrete Data implementations.
- Core does not depend on feature implementations.
- Cubits do not depend on other Cubits.
- Cubits do not expose repositories publicly.
- Screens do not receive repositories merely to construct Cubits.
- GetIt is used only at application composition boundaries.
- All production Cubits and injectable infrastructure resolve correctly.
- Route-scoped dependency resolutions produce independent instances.
- Shared repository resolutions return the same authoritative instance.
- Application teardown and test resets release owned resources.

### Persistence and concurrency validation

Verify through automated tests:

- Delayed progress loading cannot overwrite newer progress.
- Recording before initial loading completes cannot discard historical scores.
- Failed initial reads cannot silently trigger destructive writes.
- Failed writes leave the last durable snapshot unchanged.
- Concurrent catalog mutations are serialized and never lost.
- Previously emitted snapshots cannot be mutated through nested collections.
- Repeating a question never exceeds the current XP maximum.
- A 5 XP result can improve to 10 XP.
- A 10 XP result cannot decrease after a later assessment.
- Deleted questions cannot regain orphaned progress through stale actions.
- Existing SharedPreferences, secure-storage, and Sembast records remain readable.
- Existing version 1 backup files remain compatible.
- Question import and complete backup restoration retain their distinct ID policies.
- Partial restore failures remain distinguishable from validation failures.
- Backups never contain API keys or sensitive diagnostics.

### Chat and AI validation

Verify through existing fake-provider tests and controlled failure scenarios:

- All existing chat contexts remain functional.
- History loads before a history-backed session becomes usable.
- Free chat creation and empty conversation cleanup remain correct.
- Pending messages are persisted before sending where required.
- Sending, streaming, cancellation, retry, and interruption recovery remain correct.
- Leaving a chat during generation does not cause duplicate writes or stale state emissions.
- Settings changes during streaming are applied at the appropriate time.
- AI completion updates the authorized question through Domain rather than a Cubit callback.
- AI tools cannot complete unrelated questions.
- Exa, Brave, and Tavily settings remain independently configurable.
- AI connection testing preserves existing provider behavior.
- Raw exceptions and credentials never appear in user-facing failures.
- Vacancy generation, cancellation, preview editing, and saving remain functional.

### Manual UI and integration validation

Use the existing application smoke test on an available target:

```bash
flutter test integration_test/app_smoke_test.dart -d <device-id>
```

Manually verify:

- Launch with existing user data without clearing storage.
- Home loading, progress summaries, retry, and new-topic creation.
- Topic editing, question creation, modification, and deletion.
- Practice sessions with both self-assessment outcomes.
- AI-assisted question completion and return to practice.
- Search results and navigation.
- Language and theme changes without losing the current route.
- AI disable and re-enable behavior.
- Chat creation, history persistence, deletion, and restoration.
- Long streaming messages, scrolling, input preservation, retry, and cancellation.
- Vacancy generation and saving into new and existing topics.
- Backup export, merge, replacement, and partial failure handling.
- Existing deep links, browser navigation, swipe-back gestures, and platform back handling.
- Telegram host theme precedence, navigation, and initialization.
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

Keep the existing platform configuration and SPM integration unchanged.

Windows-specific verification requires a Windows host. Record unavailable checks separately.

## Acceptance Criteria

- All feature modules communicate exclusively through public Domain contracts.
- The feature dependency graph contains no cycles.
- Centralized GetIt and Injectable composition replaces production fallback constructors and scattered manual registrations.
- Application-scoped repositories have a single authoritative instance.
- Route-scoped Cubits are created and disposed through `BlocProvider`.
- Screens do not construct Cubits manually or forward repositories into them.
- No Cubit exposes its repository or depends directly or indirectly on another Cubit for business operations.
- Business mutations and coordination are removed from widgets and route definitions.
- Domain contracts no longer expose JSON-specific operations or storage-shaped documents.
- Expected recoverable failures use the shared typed result infrastructure.
- User-facing failures are localized and contain no raw sensitive diagnostics.
- Published snapshots and nested collections are immutable.
- Initial loading and concurrent mutations cannot silently discard persisted progress.
- Chat, AI tools, history, catalog, training, preferences, vacancy generation, and backup workflows retain their existing behavior.
- Existing data remains accessible without manual migration or storage reset.
- Existing routes, platform behavior, localization, and UI appearance are preserved.
- Automated architecture checks prevent the identified boundary violations from returning.
- Static analysis, code generation checks, and all available non-manual automated tests pass.
- Architectural documentation accurately describes the implemented dependency graph and development conventions.
