# Architecture

Devmate is an offline technical-interview trainer built with Flutter. AI chat and
search are optional network features; the application has no Devmate backend.
The architecture decision is recorded in [ADR-0007](docs/adr/0007-feature-first-clean-architecture-and-cubit.md).

## Structure and dependencies

```text
lib/
├── app/                 # bootstrap, dependency registration, router
├── core/                # shared design system, platform integration, Result
├── features/
│   └── <feature>/
│       ├── domain/      # entities, repository/port contracts, use cases
│       ├── data/        # persistence, APIs, mappers, repository implementations
│       └── presentation/ # Cubits, states, screens and widgets
└── l10n/                # gen-l10n ARB files and generated localizations
```

Features include catalog, training, practice, search, settings, AI settings,
chat, chat history, vacancy generation and backup. A feature uses only the
layers it needs. Domain code is Dart-only and depends on contracts, not
Flutter, a service locator, or Data implementations. Presentation depends on
domain contracts; Data implements those contracts. `app/` is the composition
boundary and may know concrete implementations.

`bootstrap()` configures `get_it` / `injectable`, loads app preferences and the
catalog, and supplies dependencies through constructors. It owns the shared
settings, catalog and training Cubits and chat history for the app lifetime.
Routes create screen-scoped Cubits and their widgets close them; controllers and
subscriptions belong to the component that creates them. The router's optional
fallbacks support isolated tests; production passes its app-scoped settings and
history from bootstrap.

States are immutable and exposed by Cubits. Freezed generates state value types;
`json_serializable` is used where appropriate. Domain failures can be represented
by the shared `Result<T>`. The catalog serializes mutations to avoid interleaving
writes. Navigation uses `go_router`; localization uses Flutter gen-l10n.

## Main data flows

- `assets/data/questions{,_en}.json` → `tools/generate_catalog.py` →
  `lib/features/catalog/data/datasources/question_catalog.dart` → catalog
  repository and Cubit. Progress is stored locally by the training feature;
  the better self-assessed score wins when an answer is repeated.
- Chat and vacancy Cubits use domain session ports. The Data provider adapts
  OpenAI-compatible streaming and tool results to immutable message events.
  Chat history persists separately; AI settings and API keys use secure storage
  as described in [ADR-0002](docs/adr/0002-ai-keys-in-secure-storage.md).
- Backup uses a domain coordinator and Data codecs/platform adapters. The
  `devmate-backup` v1 format and its secret exclusions remain unchanged; see
  [ADR-0006](docs/adr/0006-backup-envelope-format.md). Restore is sequential,
  not atomic: an error can leave changes that were already written in place.

## Development and verification

- After changing Freezed, JSON serialization or injectable declarations, run
  `dart run build_runner build`; generated Dart files are committed. CI verifies
  generation and the catalog are up to date.
- Run `flutter analyze` and relevant tests. `test/features/` exercises Cubits,
  use cases and repositories; `test/data/` covers existing persistence and
  provider behavior; `test/ui/` and `test/visual_test.dart` cover widgets.
- `test/manual/` may call real AI services if local configuration is present;
  do not run it without permission. `integration_test/` requires a supported
  running device or emulator and is not exercised by the standard CI job.
- CI also checks formatting, tests with coverage, and a web chat keyboard test
  in Chrome. A web build or analyzer pass alone does not establish native or
  runtime behavior on all platforms.

See the [ADR index](docs/adr/README.md) for storage, design-system,
localization, and backup decisions.
