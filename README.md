# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required). See the full architecture doc for the module layout,
dependency/permissions plans, and the 12-milestone schedule.

## Current status

**Milestone 1 — Project foundation & UI.** This commit contains:

- A modular Gradle project (version-catalog driven) targeting `compileSdk
  35`, `minSdk 26`.
- The Compose dark theme (blue/cyan accents) and navigation graph.
- Ten empty screen stubs: Chat, History, Memory, Device Control,
  Automation, Voice Settings, AI Settings, Security & Privacy,
  Permissions, About.
- Placeholder package directories for every module named in the
  architecture (`core/`, `data/`, `domain/`, `ai/`, `voice/`, `memory/`,
  `automation/`, `accessibility/`, `device/`, `security/`,
  `notifications/`, `settings/`, `network/`, `utils/`), each holding a
  `.gitkeep` until its milestone arrives.
- A unit test and an instrumented-test stub.
- A GitHub Actions workflow that lints, unit-tests, and assembles a debug
  APK on every push.

No AI, voice, memory, or device-control logic yet — that begins at
Milestone 2 (Gemini integration).

## Building

Nothing is built locally. Push to `main` (or open a pull request) and
GitHub Actions will:

1. Check out the repo.
2. Install JDK 17 and the Android SDK.
3. Run lint, unit tests, and `assembleDebug`.
4. Upload `app-debug.apk` as a workflow artifact.

Download the artifact from the Actions run and sideload it onto the
device for manual testing.

## Testing this milestone

- **Automated (CI):** the Actions run must finish green, with
  `near-debug-apk` attached.
- **Manual (on-device):** install the APK; it should open directly to the
  Chat screen stub, and every navigation destination should be reachable
  without a crash.

## A note on dependency versions

`gradle/libs.versions.toml` pins a known-compatible baseline (Kotlin
2.0.21, AGP 8.6.1, Compose BOM 2024.10.01, Gradle 8.9 in CI). Verify these
against the current official compatibility matrix before relying on them
long-term — Android tooling moves quickly, and this file is meant to be
bumped deliberately, not assumed correct indefinitely.
