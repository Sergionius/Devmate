# ADR-0007: Feature-first Clean Architecture and Cubit

## Status

Accepted. Supersedes [ADR-0001](0001-state-management-without-frameworks.md).

## Context

The growing set of features made shared mutable view models and flat `data/`
and `ui/` directories harder to evolve and test independently. The migration
must preserve user-visible behavior, stored data, backup v1 and platform
integration, rather than resetting existing data.

## Decision

Organize code by feature, with Dart-only Domain contracts and use cases,
Data implementations, and Flutter Presentation. Use `flutter_bloc` Cubits and
immutable state, Freezed and `json_serializable` where appropriate, and a
shared `Result<T>` for typed failures. Configure `get_it` with `injectable` at
the app composition root; pass dependencies to features via constructors.
Application-scoped state lives for the app run, while screens own and dispose
their scoped Cubits and subscriptions. Generated Dart code is committed and CI
checks it is fresh.

## Consequences

Features have explicit testable boundaries and streaming chat exposes Domain
session events rather than mutable provider objects to Presentation. The
architecture adds code generation and wiring. Existing formats and routes remain
compatible; backup restore is sequential rather than atomic. Domain stays free
of Flutter and Data dependencies, and the locator stays out of business logic.
