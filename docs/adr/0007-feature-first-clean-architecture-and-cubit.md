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
features receive dependencies through constructors. Shared repositories and
application-owned state have app lifetimes. Route-scoped Cubits are factory
registrations, created and disposed by `BlocProvider`. Runtime route inputs use
typed factory parameters. Resource creation and teardown belong to the owning
composition boundary.

A dedicated use case is appropriate for a meaningful business operation,
coordination across Domain ports, reusable policy, or an independently testable
workflow. A Cubit may call a Domain contract directly for a simple capability
without additional policy or orchestration.

Generated build_runner code is committed and CI verifies those outputs are
fresh. Localization uses committed `gen-l10n` outputs, but CI does not currently
verify localization freshness. A deterministic architecture checker validates
source imports/exports, permitted dependency directions, feature cycles, and
prohibited service-location/presentation patterns in CI.

## Consequences

Features have explicit testable boundaries. Streaming chat exposes Domain
session events rather than mutable provider objects to Presentation. The
architecture adds code generation, composition wiring, and automated boundary
checks. Existing formats, routes, persisted data, and platform integration
remain compatible; backup restore is sequential rather than atomic. Domain stays
independent of Flutter and Data, and the locator stays out of feature logic.
