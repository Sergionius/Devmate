<!-- ralphex-base: c21b03dce4dc893ce5eb30ec5845efb2edb5e0d2 -->

# Add a Native macOS Version of Devmate
<!-- plan-slug: add-native-macos-app-with-spm -->

## Goal
Run Devmate locally as a native macOS app with `flutter run -d macos`, preserving existing functionality and storing API keys in the standard macOS Keychain. Use Swift Package Manager (SPM) only, without CocoaPods.

## Context
The repository has Flutter projects for iOS, Android, and Web, but no `macos/` directory. The installed Flutter 3.50.1 detects the Mac as a device and provides an SPM-enabled macOS template. The existing plugins declare macOS support. Chat history uses `path_provider` and Sembast; import and export use `file_picker` and `share_plus`.

`lib/data/llm_settings.dart` creates `FlutterSecureStorage` with default options. On macOS, the default Data Protection Keychain requires Keychain Sharing and provisioning. The chosen approach is the standard Keychain without Keychain Sharing. Native HTTP requests are not subject to browser CORS, but the app still needs outgoing-network permission and runtime verification.

## Scope
- Add a native macOS Flutter project using SPM for plugins.
- Configure sandbox permissions for outgoing connections and user-selected files.
- Store API keys in the standard macOS Keychain.
- Add a branded macOS icon and local-run instructions.

## Out of Scope
Distribution signing, an installer, publication, a macOS-specific UI redesign, and changes to iOS dependency management.

## Implementation Steps

### Task 1: Enable native macOS launch and persistent storage

**Files:**
- Create: `macos/` — standard Flutter platform files, including `macos/Runner.xcodeproj/project.pbxproj`, `macos/Runner/Configs/AppInfo.xcconfig`, `macos/Runner/DebugProfile.entitlements`, and `macos/Runner/Release.entitlements`
- Modify: `lib/data/llm_settings.dart`
- Modify: `.metadata` — only if Flutter updates its platform list

- [x] Generate the macOS platform with the installed Flutter SDK without replacing existing platforms; use the existing iOS application identifier, `com.devmate.devmate`.
- [x] Verify that the macOS project integrates Flutter plugins through SPM and contains neither a `Podfile` nor CocoaPods integration.
- [x] Permit outgoing network connections and read access to user-selected files in both macOS entitlement files, retaining the Flutter permissions needed for local debugging.
- [x] Configure the existing `FlutterSecureStorage` creation point to use `MacOsOptions(usesDataProtectionKeychain: false)` on macOS. Preserve other platforms’ behavior and constructor-based storage injection; do not enable Keychain Sharing.
- [x] Verify that the configured project builds and launches locally without changing iOS configuration.

#### Task 1 Execution Notes

- `flutter create --platforms=macos --org com.devmate .` (Flutter 3.50.1) generated `macos/` with the SPM-enabled template and bundle id `com.devmate.devmate` (set in `macos/Runner/Configs/AppInfo.xcconfig`). As tool side effects, `.metadata` gained the macos platform entry, `analysis_options.yaml` excludes `macos/**`, and `pubspec.lock` re-resolved a few transitive versions during the required `flutter pub get`. No Podfile, `*.podspec`, or CocoaPods integration exists; the Xcode project links `FlutterGeneratedPluginSwiftPackage` as a local Swift package.
- Discovery: on this machine (macOS 27.2, Xcode 27.1), Xcode exports `IPHONEOS/TVOS/WATCHOS/XROS/DRIVERKIT_DEPLOYMENT_TARGET=27.0` into every script phase, and the clang driver used by flutter_tools' `debug_macos_framework` step then fails with `clang: error: conflicting deployment targets, both '27.0' and '27.0' are present in environment`. Fixed locally and reversibly by unsetting those non-macOS deployment-target environment variables in the two `macos_assemble.sh` script phases of `macos/Runner.xcodeproj/project.pbxproj`, so clang only sees `MACOSX_DEPLOYMENT_TARGET=12.0`.
- Validation: `flutter analyze` — no issues; `flutter test` — all tests pass (252 passed, 2 skipped); `flutter build macos --debug` — built `build/macos/Build/Products/Debug/devmate.app` with the sandbox, `network.client`, and `user-selected.read-only` entitlements signed in; the debug binary stayed alive for 12 s with the Dart VM service listening. Runtime behaviors listed under Manual checks (Keychain persistence, import/export, provider requests) were not exercised here and remain to be verified manually.

### Task 2: Brand and document the macOS app

**Files:**
- Modify: `tools/generate_icons.py`
- Create: `macos/Runner/Assets.xcassets/AppIcon.appiconset/` — macOS icon images and `Contents.json`
- Modify: `README.md`

- [ ] Extend the existing icon generator to produce the standard macOS icon set from `assets/branding/devmate_source.png`, then apply it to the new app.
- [ ] Document `flutter run -d macos`, explain that native requests are not subject to browser CORS, and show the existing local-key option using `--dart-define-from-file=config/local.json`. Retain the warning not to distribute builds containing embedded keys.

## Validation
Automated checks on a Mac with Flutter and Xcode: `flutter analyze`, `flutter test`, and `flutter build macos`. Inspect the generated macOS project to confirm SPM integration and the absence of a `Podfile`. A successful build does not establish that networking, Keychain access, or file picking works at runtime.

Manual checks with `flutter run -d macos`: open the home screen and complete a practice flow; save an API key, restart, and confirm it persists; import JSON through the system picker, export data, and reopen chat history. With a valid personal key, use the in-app connection check and make a request to a provider affected by CORS on Web, such as z.ai. Distinguish provider availability or credential errors from CORS rather than assuming the cause. Check the window at narrow and wide sizes.

## Acceptance Criteria
- `flutter run -d macos` launches Devmate locally without CocoaPods.
- API keys persist in the macOS Keychain without Keychain Sharing or provisioning.
- Native API requests, JSON import and export, and local data persistence work.
- The macOS app has a branded icon, and the README documents local launch and the embedded-key warning.
