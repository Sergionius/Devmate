# Devmate

[![CI](https://github.com/Sergionius/Devmate/actions/workflows/ci.yml/badge.svg)](https://github.com/Sergionius/Devmate/actions/workflows/ci.yml)
[![License: PolyForm Noncommercial 1.0.0](https://img.shields.io/badge/License-PolyForm%20Noncommercial%201.0.0-orange)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-3.50.0-blue)

An offline trainer for technical interview prep. A Flutter app for iOS, Android, macOS, Windows, and Web.

[Open the Telegram Mini App](https://t.me/devmate_interview_bot/devmate)

See [ARCHITECTURE.md](ARCHITECTURE.md) for the layer map and the decisions behind it.

> The UI kit is built on [`material_ui`](https://pub.dev/packages/material_ui) and
> [`cupertino_ui`](https://pub.dev/packages/cupertino_ui) — official packages from the
> [flutter/packages](https://github.com/flutter/packages) monorepo, adopted early while Flutter
> moves these libraries out of the SDK into packages. The app layers its own design tokens
> (colors, spacing, radii, typography) on top of them in `lib/core/design_system/design_system.dart`.

## Features

- 120 questions across 10 topics: Frontend, Flutter, iOS, AI-first, architecture, O(n) complexity, JavaScript / TypeScript, algorithms and data structures, testing, system design. Full content ships in English and Russian.
- Answer in your own words → compare with the reference answer → self-assess. If an answer needs another pass, you restate it before moving on.
- Per-topic progress and XP (5 or 10 per question), stored locally on the device. Repeating a question doesn't farm points; a better self-assessment updates the result.
- Questions are bundled with the app — no account or API required for offline practice. First-time loading of the Web build requires access to the hosted app.
- Your own topics: create and edit topics by hand, save a topic the AI drafted in chat, or import topics as JSON — pasted from the clipboard or picked from a file (add or replace). Export copies the catalog to JSON or hands it to the share sheet as a file ("Save to Files", including iCloud Drive, on iOS); Windows uses a Save As dialog for JSON files. **Share instruction** gives your AI agent the exact JSON format to fill.
- Full backup: one JSON file with your topics, training progress, and settings (no API keys) to move to another device. Restore replaces everything from the file or merges it — imported topics are added and existing questions keep their best score.
- Interface language: system default, English, or Russian — switched in settings. The UI applies immediately; question content reloads on the next app start.
- AI chat per topic and per question (optional): OpenAI-compatible APIs with streaming replies — presets for z.ai GLM Coding (subscription), z.ai API, OpenAI, OpenRouter, DeepSeek, Groq, Ollama — plus a custom endpoint (BYOK). When the model returns a topic as JSON, the app detects it and offers to save it as your own. The chat is built on `openai_dart`; conversations can be saved to local chat history and are never sent through a Devmate backend.

## Getting started

Install the Flutter SDK and run:

```sh
flutter pub get
flutter run -d chrome    # Web
flutter run -d ios       # iOS: requires macOS and Xcode
flutter run -d android   # Android: requires the SDK and an emulator or device
flutter run -d macos     # macOS: requires macOS and Xcode (uses SPM, no CocoaPods)
flutter run -d windows   # Windows: requires Windows and Visual Studio with Desktop development with C++
```

Windows builds require a Windows host with Flutter 3.50.x (Dart 3.14) and Visual Studio's **Desktop development with C++** workload. Run `flutter doctor -v`, then `flutter build windows` on Windows; a Mac cannot build the Windows runner. A Windows build and launch have been confirmed on a developer machine. The intended minimum is 64-bit Windows 10 version 1809 (build 17763), but that version remains **unverified** until the app runs on it; a successful build on newer Windows does not verify compatibility with 1809.

Checks (offline, excluding optional real-provider tests): `dart format --output=none --set-exit-if-changed lib test tools integration_test`, `flutter analyze`, `dart run tools/check_architecture.dart`, and `flutter test --coverage $(find test -name '*_test.dart' ! -path 'test/manual/*')`. Web build: `flutter build web`.

## AI chat and keys

On the home screen, open **AI settings**, pick a provider or enter your own OpenAI-compatible **Base URL**, model name, and API key. The "Test connection" button sends a short paid/metered request to the provider. Then open the AI chat from a topic or question screen. Requests go **directly** to the selected provider — Devmate has no server of its own. Settings are stored in `flutter_secure_storage` (iOS and macOS Keychain, Android encrypted storage, Windows Credential Manager with encrypted local files, WebCrypto/LocalStorage in the current browser on web). On native platforms (iOS, Android, macOS, Windows) requests are not subject to browser CORS — the CORS limits below are web-only.

For a ready-to-use **local test build**, copy the example and add your own provider credentials:

```sh
cp config/local.example.json config/local.json
# Edit config/local.json, then run on your device:
flutter run -d ios --dart-define-from-file=config/local.json
# Or: flutter run -d android --dart-define-from-file=config/local.json
# Or on your Mac: flutter run -d macos --dart-define-from-file=config/local.json
# Or on Windows: flutter run -d windows --dart-define-from-file=config/local.json
# To test release locally: flutter run --release --dart-define-from-file=config/local.json
```

For web search, choose **Exa**, **Tavily**, or **Brave Search** in AI settings and supply that provider's own API key. `SEARCH_PROVIDER`, `EXA_API_KEY`, `TAVILY_API_KEY`, and `BRAVE_API_KEY` in `config/local.json` provide optional local test defaults alongside `LLM_MODEL`. Search queries go directly to the selected search provider; search results and requested local catalog/progress data go to the selected LLM. The chat can call `get_topic`, `get_questions`, `find_questions`, and `get_progress` to read local interview data, or `get_documentation` and `search_web` for current information. `propose_questions` and `propose_answer_edit` populate the existing approval cards; nothing is saved without the user pressing the confirmation button. `fetch_page` requires an Exa key and only reads previously returned HTTPS URLs. Model tool-call support varies between OpenAI-compatible endpoints. Run `flutter test test/manual/real_tools_test.dart --dart-define-from-file=config/local.json` to verify the configured model and Exa key (if present).

On web, Exa and Tavily passed CORS preflight checks; Brave Search returned HTTP 405 to browser preflight, so use Brave on native devices only. These checks do not guarantee authenticated requests succeed; use the in-app search test with your key.

`config/local.json` is Git-ignored. Debug, profile, and release builds read these compile-time defaults; any settings saved in the app take precedence, including an explicitly cleared key. To restore defaults after clearing settings, remove the saved app data. **Do not distribute a build made with this file**: build-time defines are not a secret store, and the API key can be extracted from the binary. For distributable builds, omit the file and enter your key in the app instead. The app does not load or bundle `.env` files; `assets/config/.env` is used only by optional manual network tests and is excluded from Git and app assets.

Web requires HTTPS (or localhost) for WebCrypto and CORS headers from the API (see the table below); a server without CORS won't work in the browser without your own proxy. For a local HTTP API on Android, cleartext traffic may need to be enabled separately — this build does not enable it.

### CORS on web

A browser can only call APIs that respond with CORS headers. Verified in November 2026; re-checked on 2026-11-15 with OPTIONS-preflight probes against every endpoint:

| Provider | Works on web |
|---|---|
| OpenAI | ✅ |
| OpenRouter | ✅ |
| Groq | ✅ |
| z.ai GLM Coding (subscription) | ❌ on web — the endpoint serves native apps fine but returns no CORS headers on preflight, so the browser blocks every request |
| z.ai API (pay per token) | ❌ on web (same preflight problem); iOS/Android require account balance |
| DeepSeek | ✅ — re-checked 2026-11-15: preflight and responses carry proper CORS headers (verified via probes; no live-key generation test was run) |
| Ollama | only with `OLLAMA_ORIGINS=*` |

The GLM Coding Plan subscription works through a separate endpoint, `https://api.z.ai/api/coding/paas/v4`, exposed as the "z.ai GLM Coding (subscription)" preset. Use it in the iOS/Android/macOS/Windows app: on web the endpoint rejects CORS preflight, so requests never leave the browser (the app shows `ClientException: Failed to fetch`). The regular `https://api.z.ai/api/paas/v4` charges tokens against your balance and returns error 1113 "Insufficient balance" once it runs out; the app surfaces this as a clear balance message.

On native iOS, Android, macOS, and Windows, requests are not subject to browser CORS because native HTTP requests skip browser preflight. Provider availability and credentials still need to be verified on each platform. To use z.ai endpoints in a browser, you need your own proxy server.

Questions live in `assets/data/questions.json` and `assets/data/questions_en.json`. After editing them, run `python3 tools/generate_catalog.py` to rebuild `lib/features/catalog/data/datasources/question_catalog.dart`; do not edit the generated file by hand. Code is organized by feature under `lib/features/`. Domain contracts are Dart-only, features depend on other features only through public Domain contracts, and the dependency graph is checked in CI by the semantic Dart architecture checker (`dart run tools/check_architecture.dart`). Shared repositories are app-scoped; route-scoped Cubits are factory-created through Injectable and owned by `BlocProvider`. Catalog loading gates normal startup: a failed initial read shows a blocking error with explicit retry, while progress recovery remains independent. See [ARCHITECTURE.md](ARCHITECTURE.md) for dependency directions, registration patterns, startup behavior, and local validation. There is no automatic scoring of free-form answers yet: the user compares their answer against the reference on their own.

## Icons

The source image is `assets/branding/devmate_source.png`. After changing it, install Pillow (`python3 -m pip install Pillow`) and run `python3 tools/generate_icons.py`: the script regenerates the iOS and macOS app icons, `windows/runner/resources/app_icon.ico`, the Android icons (regular, adaptive, and monochrome), plus the Web icon, favicon, and the monochrome Android notification icon `@drawable/ic_stat_devmate`. Use this asset as the small icon for local notifications. Push notifications are not set up yet; the Android manifest only carries reserved metadata for a possible future integration.

## Content provenance

All question content — 120 questions in both Russian and English — and the branding artwork (`assets/branding/devmate_source.png`) were created for this project by the author with the help of AI assistants. No third-party copyrighted content is bundled, and everything in `assets/` is covered by the repository license.

## License and contributions

The code and content in this repository are available under the [PolyForm Noncommercial License 1.0.0](LICENSE): you can use, study, modify, and redistribute Devmate for any noncommercial purpose. Bug reports and pull requests are welcome — contributing does not require a commercial license. See [CONTRIBUTING.md](CONTRIBUTING.md) for the developer workflow and [SECURITY.md](SECURITY.md) for private vulnerability reporting.

Commercial use of the code or content (for example, releasing paid or ad-supported apps based on it) is not covered by this license and requires a separate agreement with the author — open an issue to ask.

By opening a pull request, you agree that your contribution may be included in Devmate and used, licensed, and relicensed by the maintainer without restriction, including in commercial releases of the app.
