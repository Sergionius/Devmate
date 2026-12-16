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

## Startup, dependency lifetimes and ownership

Bootstrap configures the dependency container once, loads saved settings, then
selects the built-in catalog language and resolves the lazy catalog/progress
repositories. `StartupCubit` loads the catalog before creating the normal router
or starting progress initialization. A catalog failure leaves the application
on a blocking localized error screen; Retry calls `loadSnapshot()` again using
the same dependencies and container. The initial route/deep link remains
available through recovery. Progress initialization is independent after the
catalog succeeds: its failure is handled by Home's existing loading/error/retry
experience and does not block the rest of the application.

Persistent catalog repositories expose `unread`, `failed`, and `loaded`
initialization states. Mutations, replacement/reset, and export are barred until
a successful initial snapshot is published. Snapshot reads publish only after
all catalog documents have been read. `loadSnapshot()` initializes or
intentionally refreshes catalog storage; `ProgressReader.ensureInitialized()`
is idempotent and shares an in-flight initial read, while `load()` deliberately
rereads storage for workflows such as backup, restore safeguards, and AI progress
queries. A failed refresh preserves the last successful snapshot.

- **Application-scoped dependencies:** Injectable production registrations own
the authoritative catalog and progress repositories. Narrow capability aliases
  resolve to those same instances; disposal is attached only to the aggregate
  repository registration. `CatalogLanguageSelection` is application runtime
  configuration set after preferences load and before lazy catalog resolution.
  Bootstrap/DI owns teardown; `DevmateApp` does not dispose dependencies it does
  not own.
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
exceptions, credentials, or diagnostics. Expected failures remain typed rather
than being thrown and reduced to nullable values or booleans. Catch expected
infrastructure exceptions at the Data boundary; unexpected programming errors
must propagate with their stack traces.

Use a dedicated use case when it expresses a meaningful business operation,
coordinates multiple Domain contracts, owns a policy used by more than one caller,
or merits an independently testable workflow. Directly call a Domain contract
from a Cubit when the operation is a simple capability with no separate policy or
coordination to encapsulate. Widgets and routes arrange presentation and
navigation; they do not contain business mutations, access repositories, or
implement business completion rules. Screens render immutable Bloc state and
send user intents to Cubit commands. Use `BlocBuilder` for state-dependent
rendering, `BlocSelector` for a small immutable projection, and `BlocListener`
for one-time effects; use `context.read<Cubit>()` to invoke commands outside
rendering. Do not mix builder state with independent Cubit reads in the same
render path.

Freezed is used for immutable state/value types where useful; JSON serialization
belongs in Data/transfer boundaries. Repository implementations serialize
mutations where needed to prevent lost writes. Localization uses Flutter's
standard `gen-l10n` workflow.

GoRouter owns application page navigation (`context.push/go/pop`). Keep
`Navigator.pop` for Flutter-managed dialogs, modal sheets, action sheets, and
form-result dismissal. Chat routes use scenario-specific presentation data:
required topic/question inputs remain non-nullable, optional data is explicit,
and unrelated placeholder values are not used. Avoid forced null assertions
when promotion or a sound representation can express the invariant.

Route declarations are grouped under `lib/app/routes/` (`home_routes.dart`,
`chat_routes.dart`, `settings_routes.dart`, and `training_routes.dart`); shared
page transition construction is in `route_page.dart`. `lib/app/router.dart` is
the global router factory and assembly boundary. GetIt access is permitted only
in `lib/app/bootstrap.dart`, `lib/app/router.dart`, and `lib/app/di/injection.dart`;
route factory callbacks keep resolution there rather than in feature code.

After changing Freezed, JSON serialization, or Injectable declarations, run
`dart run build_runner build`; rerun to confirm deterministic output. After ARB
changes, run `flutter gen-l10n`; CI does not currently check generated
localization files for freshness.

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

The architecture checker uses Dart AST inspection and resolved declarations
where needed (including capability/getter exposure, provider lookups,
constructor dependencies, and dependencies hidden behind barrels). It enforces
Domain dependency policy, feature cycles, widget repository isolation,
Cubit/provider composition, and the narrowly approved locator boundary, and
fails clearly when required semantic resolution is unavailable. Generated files
are excluded; legitimate composition and modal-navigation patterns remain
allowed. `test/architecture/architecture_rules_test.dart` checks production and
invalid/valid fixtures. Run `dart run tools/check_architecture.dart` locally;
CI runs it alongside formatting, analysis, generated-output/catalog freshness,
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
