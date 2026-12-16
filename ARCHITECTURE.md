# Architecture

Devmate is an offline technical-interview trainer built with Flutter. AI chat and
search are optional network features; there is no Devmate backend. The main
architecture decision is recorded in [ADR-0007](docs/adr/0007-feature-first-clean-architecture-and-cubit.md).

## Source layout and dependency rules

```text
lib/
├── app/                  # bootstrap, DI modules, router, app widget
├── core/                 # framework-neutral shared contracts/utilities and UI/platform adapters
├── features/
│   └── <feature>/
│       ├── domain/       # entities, public ports, use cases
│       ├── data/         # persistence/network implementations, codecs, mappers
│       └── presentation/ # Cubits, states, screens and widgets
└── l10n/                 # ARB sources and generated localizations
```

A feature may omit layers it does not need. Keep dependencies pointed inward:

```text
Presentation -> that feature's Domain
Data         -> that feature's Domain
app          -> feature Domain, Data, and Presentation (composition only)
Core         -> no feature implementation
```

Domain is Dart-only: it must not import Flutter, DI, storage/network plugins,
serialization libraries, application composition, Data, or Presentation. Features
may communicate across boundaries only through public Domain contracts; keep the
feature dependency graph acyclic. Presentation must not import concrete Data,
and Data must not import Presentation. A handwritten barrel is not an exception:
its own exports are checked too. Generated implementation files are excluded
from handwritten-code rules; do not put handwritten code in generated files.

`get_it` is a composition tool, not a feature service locator. Direct locator
access is limited to `lib/app/bootstrap.dart`, `lib/app/router.dart`, and
`lib/app/di/injection.dart`. Other application and feature code receives its
requirements through constructors or providers.

## Dependency lifetimes and ownership

- **Application-scoped dependencies:** Injectable registers shared repositories,
  platform services, `AppEnvironment`, and the app-scoped lazy-singleton
  `SettingsCubit`. Bootstrap
  creates and registers the catalog and progress repositories after startup data
  is available. `DevmateApp` provides app-owned values with `.value`; it does not
  dispose objects it does not own. Bootstrap/DI owns teardown for its resources.
- **Route-scoped Cubits:** Cubits are factory registrations and are created with
  `BlocProvider(create: ...)` at the route boundary. The provider closes the Cubit
  when the route subtree is removed. Do not construct Cubits in screens/widgets,
  pass repositories to screens so they can construct Cubits, or have one Cubit
  depend on another Cubit.
- **Shared repositories:** A shared repository has one authoritative app-level
  instance. Consumers depend on the narrowest Domain port they need (for example,
  catalog read versus edit, or progress read versus record/reset). Never create a
  private competing store in a feature or Cubit.
- **Runtime factory parameters:** Route-specific values are factory parameters,
  not global mutable state. `TopicCubit` receives a topic ID; `PracticeCubit`
  receives a topic and starting index; `ChatCubit` receives a
  `ChatCubitParameters` value. Register runtime-created resources at the
  composition boundary and dispose them there.

### Registering a route Cubit

Annotate a factory Cubit and inject Domain contracts through its constructor:

```dart
@injectable
class ExampleCubit extends Cubit<ExampleState> {
  ExampleCubit(this._reader) : super(const ExampleState());
  final ExampleReader _reader;
}
```

Consume it at the route boundary and let `BlocProvider` own its lifetime:

```dart
BlocProvider(
  create: (_) => container<ExampleCubit>(),
  child: const ExampleScreen(),
)
```

For routes with runtime inputs, mark the constructor argument `@factoryParam`
and pass it to the generated factory, as `TopicCubit` and `ChatCubit` do. Keep
screen constructors presentation-only; screens use `context.read`/`BlocBuilder`
and receive display data or simple flags rather than repositories or DI handles.

## Domain contracts, state and failures

Use narrow repository/port interfaces to express the capability a consumer needs,
not storage-shaped documents or implementation classes. Domain entities and
published snapshots are immutable, including nested collections. Repository
mutations return typed `Result<T>` values for expected recoverable failures;
Presentation maps failure codes to localized messages and does not display raw
exceptions, credentials, or diagnostics.

Use a dedicated use case when it expresses a meaningful business operation,
coordinates multiple Domain contracts, owns a policy used by more than one caller,
or merits an independently testable workflow. Directly call a Domain contract
from a Cubit when the operation is a simple capability with no separate policy or
coordination to encapsulate. Widgets and routes arrange presentation and
navigation; they do not contain business mutations.

Freezed is used for immutable state/value types where useful; JSON serialization
belongs in Data/transfer boundaries. Repository implementations serialize
mutations where needed to prevent lost writes. Localization uses Flutter's
standard `gen-l10n` workflow.

After changing Freezed, JSON serialization, or Injectable declarations, run
`dart run build_runner build`; CI checks those generated Dart outputs for
freshness. After ARB changes, run `flutter gen-l10n`; CI does not currently check
generated localization files for freshness.

## Main data flows and compatibility

- `assets/data/questions{,_en}.json` → `tools/generate_catalog.py` → generated
  catalog source → catalog repository and Domain readers. Training progress is
  stored locally; a repeated answer cannot reduce the saved score.
- Chat and vacancy workflows use Domain session/parser contracts. Data adapts
  provider streaming and tools to Domain events. Chat history is stored locally
  by its Data implementation; AI settings and API keys use secure storage as
  described in [ADR-0002](docs/adr/0002-ai-keys-in-secure-storage.md).
- Backup coordinates Domain contracts and Data codecs/platform adapters. The
  `devmate-backup` v1 format and secret exclusions remain unchanged; see
  [ADR-0006](docs/adr/0006-backup-envelope-format.md). Restore is sequential,
  not atomic: an error can leave changes that were already written in place.

## Local validation and generation

```sh
flutter pub get
flutter gen-l10n
dart run build_runner build
python3 tools/generate_catalog.py
dart format --output=none --set-exit-if-changed lib test tools integration_test
flutter analyze
dart run tools/check_architecture.dart
flutter test --coverage $(find test -name '*_test.dart' ! -path 'test/manual/*')
```

The architecture checker parses Dart import/export directives (including
conditional URIs), resolves project-relative and package URIs, reports source
locations and violated rules. `test/architecture/architecture_rules_test.dart`
invokes it against both the production graph and invalid fixtures. CI runs the
checker alongside formatting, analysis, build_runner/catalog freshness,
coverage, and the browser keyboard scenario.

`test/features/` exercises Cubits, use cases, and contracts; `test/data/` covers
persistence and provider behavior; `test/ui/`, `test/widget_test.dart`, and
`test/visual_test.dart` cover rendered behavior. `test/manual/` can call metered
AI providers when local credentials are available; do not run it without
explicit authorization. `integration_test/` requires a connected supported
device/emulator. Browser, device, and platform build checks are only passed when
actually run on an available target; an analyzer or host build does not prove
runtime compatibility on every platform.

See the [ADR index](docs/adr/README.md) for storage, design-system,
localization, and backup decisions.
