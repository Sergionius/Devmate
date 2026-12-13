<!-- ralphex-base: 1dc06b78b8f899e197b5a02d2e9bdaea18d9b609 -->

# Add a Native Windows App

<!-- plan-slug: add-native-windows-desktop-app -->

## Goal

Run Devmate as a native Windows desktop app on Windows 10 version 1809 (build 17763), 64-bit, and Windows 11. Preserve the existing app behavior while making JSON exports use a Windows “Save As” dialog.

## Context

Devmate has Flutter targets for iOS, Android, macOS, and Web, but no `windows/` directory or Windows entry in `.metadata`. Its application code already uses desktop-compatible Flutter UI and Windows-capable plugins for preferences, secure storage, chat history, file picking, sharing, and links.

`lib/data/transfer_defaults.dart` currently sends JSON exports through `share_plus`. Both question and full-backup exports call that function through the injectable `shareJsonFile` callback in `lib/ui/data_settings_screen.dart`. The installed `file_picker` API offers `FilePicker.saveFile(fileName:, bytes:, mimeType:)`; on Windows it writes the selected file and returns `null` if the dialog is cancelled. Text sharing can continue using `share_plus`.

Windows 10 build 17763 is a prudent minimum for the current dependencies, but repository inspection cannot establish runtime compatibility. A Windows machine with Flutter and Visual Studio’s C++ desktop tools is required to build and verify it.

## Scope

Generate the native Windows runner, add the existing branded artwork as its icon, use “Save As” for Windows JSON exports, and document how to run and validate the app on Windows.

## Out of Scope

A Windows installer, store publication, automatic Windows releases, and changes to the other platforms’ export behavior.

## Implementation Steps

### Task 1: Create the Windows Flutter target and icon

**Files:**
- Create: `windows/` — Flutter-generated runner and build files; exact contents are determined by the installed Flutter template
- Modify: `.metadata`
- Modify: `analysis_options.yaml`
- Modify: `tools/generate_icons.py`

- [x] Generate the Windows target with Flutter using the project’s existing `com.devmate` organization; retain the existing platform targets and application code.
- [x] Generate `windows/runner/resources/app_icon.ico` from `assets/branding/devmate_source.png` in the existing icon script, then run that script so the Windows runner contains the branded icon.
- [x] Add `windows/**` to the analyzer’s generated-platform exclusions, following the existing platform entries. Check the generation diff for unrelated template changes before retaining them.
- [ ] On Windows, confirm that `flutter build windows` produces a runnable application.

## Execution Notes

- The machine’s global Flutter config had `enable-windows-desktop: false`, so `flutter create --platforms=windows` silently skipped generation ("Wrote 0 files"). The `FLUTTER_WINDOWS=true` override was insufficient because Flutter 3.50 resolves features in the order project manifest > global config > environment variable. Resolved by temporarily running `flutter config --enable-windows-desktop`, generating the target, then restoring the flag with `--no-enable-windows-desktop` (verified restored to `false`). No repository file depends on the flag.
- `flutter create` runs also regenerated `pubspec.lock` dependency resolutions; that unrelated churn was reverted each time.
- The generation diff contains only the Task 1 files: `windows/`, `.metadata`, and the `windows/**` analyzer exclusion (added by the tool itself, placed after `macos/**`). `shared_preferences_windows`, `windows_file_picker`, and `path_provider_windows` are Dart-only plugins (`dartPluginClass`), so their absence from the native `windows/flutter/generated_plugins.cmake` is expected; it lists `flutter_secure_storage_windows`, `url_launcher_windows`, `share_plus`, and the `jni` FFI plugin.
- The system Python lacks Pillow, so the icon script was run via an ephemeral `uv run --python 3.12 --with pillow` environment (no global install). Regenerating all platform icons produced byte-identical files for iOS, macOS, Android, and Web; only the new `windows/runner/resources/app_icon.ico` (7 embedded sizes, 16–256 px) was added, and its 256 px frame is pixel-identical to the downscaled `devmate_source.png` (mean channel diff 0.0).
- Checkbox 4 ("On Windows, confirm that `flutter build windows` produces a runnable application") is not executable on this macOS development machine: `flutter build windows` reports "build windows is not currently supported" outside Windows and would additionally require Visual Studio C++ desktop tools. It remains unchecked and is covered by the Windows-machine steps under Validation; Windows 10 1809 and Windows 11 behavior stays unverified until those checks run.

### Task 2: Save JSON exports directly on Windows

**Files:**
- Modify: `lib/data/transfer_defaults.dart`

- [ ] In `defaultShareJsonFile`, select the Windows-specific path only for native Windows. Pass UTF-8 encoded JSON, the existing `.json` filename, and `application/json` to `FilePicker.saveFile`.
- [ ] Treat a cancelled Save As dialog as a normal cancellation. Preserve the existing `share_plus` path on other platforms and preserve text sharing on Windows.
- [ ] Keep the existing `DataSettingsScreen.shareJsonFile` callback contract so both question and full-backup exports use the new behavior without changing their callers.

### Task 3: Document Windows development and behavior

**Files:**
- Modify: `README.md`

- [ ] Add Windows to the supported-platform list and show `flutter run -d windows` with the Windows build-tool prerequisites.
- [ ] Describe Windows secure key storage, native provider requests, JSON Save As exports, and how the Windows icon is regenerated.
- [ ] Keep the warning against distributing builds containing keys supplied through `--dart-define-from-file`.

## Validation

- On the existing development machine: run `flutter analyze` and `flutter test`; check that the generated icon exists and that the Windows target is recorded in `.metadata`. These checks do **not** establish Windows runtime behavior.
- On a Windows 10 1809 (build 17763) 64-bit machine with Flutter and Visual Studio C++ desktop tools: run `flutter doctor -v`, `flutter pub get`, `flutter build windows`, and `flutter run -d windows`. Repeat a launch check on Windows 11 if available. If Windows 10 1809 cannot be tested, report that version as unverified rather than claiming it is supported.
- Manually on Windows: complete an offline practice flow; save an API key, restart, and confirm it persists; open chat history; import a JSON file; export both questions and a full backup to chosen paths, inspect their contents, and restore the backup. Cancel each Save As dialog and confirm no error is shown or file created. Check a narrow and a wide window.
- With a valid personal key, run the in-app provider connection check and make a chat request. A successful build alone does not verify networking or credential storage.
- Confirm that JSON exports on the existing platforms still use their current sharing flow.

## Acceptance Criteria

- The native Windows application builds and launches, with the Devmate icon.
- Windows JSON exports open Save As, write valid files to the selected location, and cancel without an error; other platforms retain their existing behavior.
- Offline practice, local data, key persistence, import/restore, and configured AI requests work in Windows runtime checks.
- The documented minimum is Windows 10 version 1809, build 17763, only if verified on that version; otherwise the documentation clearly identifies the tested minimum.
