# Contributing to Devmate

Thank you for helping improve Devmate! This guide covers the local developer workflow and what to include in a pull request.

## Development setup

1. Install Flutter 3.50.x with Dart `^3.14.0` (see `pubspec.yaml`) from the [Flutter SDK instructions](https://docs.flutter.dev/get-started/install).
2. Get dependencies:

   ```sh
   flutter pub get
   ```

3. Run the app on your platform of choice:

   ```sh
   flutter run -d chrome    # Web
   flutter run -d ios       # iOS: requires macOS and Xcode
   flutter run -d android   # Android: requires the SDK and an emulator or device
   ```

## Checks

Run the analyzer and non-manual tests before submitting a PR:

```sh
dart format --output=none --set-exit-if-changed lib test tools integration_test
flutter analyze
dart run tools/check_architecture.dart
flutter test --coverage $(find test -name '*_test.dart' ! -path 'test/manual/*')
```

The architecture checker combines Dart AST inspection with resolved types to
enforce Domain dependency policy, feature isolation/cycles, repository privacy
in widgets and Cubits, provider/composition rules, and the approved GetIt
boundary. It checks deliberately invalid and valid fixtures under
`test/architecture/`; required semantic resolution failures are reported rather
than treated as compliant. Run `dart run tools/check_architecture.dart` locally.

When changing Freezed, JSON serialization, or Injectable declarations, run
`dart run build_runner build` and rerun it to confirm deterministic output; commit
the generated Dart files. When changing ARB files, run `flutter gen-l10n`. When
changing question JSON, run `python3 tools/generate_catalog.py`. CI checks
build_runner-generated Dart
outputs and the catalog for freshness; it does not currently verify generated
localization files for freshness.

Tests in `test/manual/` can send real, paid/metered requests to configured AI and search providers. Do not run them without explicit authorization. The normal offline command above excludes them. They skip when `assets/config/.env` is absent; to run them intentionally, create that file with your own credentials and invoke only the specific authorized test. **Never commit the file**; it is Git-ignored and is not bundled with the app. A plain `flutter test` may discover these tests whenever credentials are configured, so prefer the explicit non-manual command for routine checks.

### App widget tests

For tests that create the application router and DI container, use
`testAppWidgets` from `test/support/test_app.dart`. Call
`await harness.createApp(...)` inside the callback, then pump `harness.app` or
use `harness.app.router`. The harness unmounts the widget tree and disposes the
router and dependencies even if an assertion fails. Startup tests should use
controlled catalog/progress dependencies to verify catalog-before-progress
ordering, blocked startup on catalog failure, and explicit retry through the
same dependency container.

Do not move this cleanup to `addTearDown`: by then Flutter no longer drives the fake clock needed by repository futures. The harness advances virtual time and yields to real database operations while resetting the container. A reset that exceeds five seconds of **virtual** time fails the test instead of silently blocking the suite.

Aim for under two minutes for the offline command above. If it reaches five minutes, stop and investigate the last active tests with `--reporter expanded` rather than increasing timeouts.

## Working with content

- **Questions** live in `assets/data/questions.json` (Russian) and `assets/data/questions_en.json` (English) — the single source of truth. After editing either file, regenerate the catalog:

  ```sh
  python3 tools/generate_catalog.py
  ```

  `lib/features/catalog/data/datasources/question_catalog.dart` is generated — do not edit it by hand.
- **Translations** are in `lib/l10n/app_en.arb` (source of truth) and `lib/l10n/app_ru.arb`. Generated localization classes (`lib/l10n/app_localizations*.dart`) update automatically via `flutter gen-l10n` when you run `flutter pub get` (`generate: true` in `pubspec.yaml`).
- **Icons** are generated from `assets/branding/devmate_source.png` by `python3 tools/generate_icons.py` (requires Pillow). Do not edit generated icon assets by hand.

## Pull requests

- Keep one topic per PR; describe what changed and why.
- Keep formatting, `flutter analyze`, the architecture checker, and the offline non-manual tests green.
- PR descriptions are welcome in English or Russian.
- Note that new user-facing strings need both `.arb` files; new question content needs both question JSON files.

## Licensing

Devmate is licensed under the [PolyForm Noncommercial License 1.0.0](LICENSE). By opening a pull request you agree that your contribution may be included in Devmate and used, licensed, and relicensed by the maintainer without restriction, including in commercial releases of the app.

## Security

Do not open public issues for suspected vulnerabilities — see [SECURITY.md](SECURITY.md) for how to report them privately.
