# ADR-0007: Feature-first Clean Architecture and Cubit

## Status

Accepted. Supersedes [ADR-0001](0001-state-management-without-frameworks.md).

## Context

The growing set of features made shared mutable view models and flat `data/` and
`ui/` directories harder to evolve and test independently. The migration must
preserve user-visible behavior, stored data, backup v1, and platform integration
rather than resetting existing data.

## Decision

Organize application code by feature, with Dart-only Domain contracts and use
cases, Data implementations, and Flutter Presentation. Feature-to-feature
communication is through public Domain contracts only; the feature dependency
graph is acyclic. Domain does not depend on Flutter, DI, storage/network
implementations, serialization, app composition, Data, or Presentation. Core
contains shared utilities and UI/platform adapters but never imports feature
implementations. Presentation cannot import concrete Data, and Data cannot
import Presentation.

Use `flutter_bloc` Cubits with immutable state and a shared `Result<T>` for
expected recoverable failures. Use Freezed and JSON serialization where
appropriate, keeping serialization at Data/transfer boundaries. Use narrow
Domain ports and immutable published snapshots rather than storage-shaped
contracts. User-visible errors are localized; raw exceptions and secrets remain
internal.

Configure `get_it` with `injectable` at the application composition boundary.
Only bootstrap, router, and DI configuration may access the service locator;
features receive dependencies through constructors. Injectable owns the
production catalog and progress repositories as authoritative instances; their
narrow capability registrations are aliases, and disposal belongs only to the
aggregate owning registration. Catalog language selection is application-owned
runtime configuration set after saved preferences load and before lazy catalog
resolution. Shared repositories and application-owned state have app lifetimes.
Route-scoped Cubits are factory registrations, created and disposed by
`BlocProvider`. Runtime route inputs use typed factory parameters.

Startup configures dependencies once and loads preferences before selecting the
catalog language. Catalog initialization must succeed before the normal router
is created and before progress initialization begins. A failed catalog load
shows a blocking localized error with explicit Retry, reusing the same container
and dependencies. Progress failures remain recoverable through Home's separate
progress retry flow. Persistent catalog mutations/transfers require a successful
initial snapshot; catalog refresh and deliberate progress storage reloads remain
distinct from idempotent progress initialization.

A dedicated use case is appropriate for a meaningful business operation,
coordination across Domain ports, reusable policy, or an independently testable
workflow. A Cubit may call a Domain contract directly for a simple capability
without additional policy or orchestration. Screens render immutable Bloc state
and issue user intents through Cubit commands: use `BlocBuilder` for rendering,
`BlocSelector` for focused immutable projections, `BlocListener` for one-time
effects, and `context.read` for commands. Widgets never access repositories or
implement business completion rules. GoRouter manages application pages;
`Navigator.pop` remains appropriate for Flutter-managed modal dismissal.
Expected recoverable failures use typed `Result` outcomes and localized
presentation; unexpected programming errors propagate rather than being
converted to ordinary failures. Presentation scenarios keep required values
non-nullable and avoid placeholder data or avoidable forced assertions.

Generated build_runner code is committed and CI verifies those outputs are
fresh. Localization uses committed `gen-l10n` outputs, but CI does not currently
verify localization freshness. Application route composition is centralized in
`lib/app/router.dart` and organized into `lib/app/routes/` modules; GetIt remains
restricted to bootstrap, router, and DI configuration. A deterministic semantic
Dart architecture checker validates dependency declarations/references,
permitted dependency directions, feature cycles, repository exposure, widget
and Cubit boundaries, and approved composition exceptions in CI. Run
`dart run tools/check_architecture.dart` locally; use `dart format --output=none
--set-exit-if-changed lib test tools integration_test`, `flutter analyze --no-pub`,
`dart run build_runner build` (twice to check determinism), and the offline test
command documented in `ARCHITECTURE.md` for local verification.

## Consequences

Features have explicit testable boundaries. Streaming chat exposes Domain
session events rather than mutable provider objects to Presentation. The
architecture adds code generation, composition wiring, and automated boundary
checks. Existing formats, routes, persisted data, and platform integration
remain compatible; backup restore is sequential rather than atomic. Domain stays
independent of Flutter and Data, and the locator stays out of feature logic.
