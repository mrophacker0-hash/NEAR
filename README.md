# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 2 — Gemini integration & personality.** Builds on Milestone 1
with:

- Firebase initialized at app startup, with App Check (debug provider in
  debug builds, Play Integrity in release builds).
- `AiService` interface + `GeminiAiService` implementation talking to
  Gemini through Firebase AI Logic (Gemini Developer API backend,
  `gemini-2.5-flash`).
- A central `PersonalityConfig` holding NEAR's system instruction.
- A working Chat screen: send a message, see NEAR's reply, with a typing
  indicator and inline error messages.
- A debug-only helper on the About screen that surfaces the Firebase App
  Check debug token, since this workflow has no Android Studio Logcat
  pane to read it from directly.

Still not implemented: multilingual handling, voice I/O, persistent
memory, device control, automation, security beyond App Check — all
later milestones.

## One-time setup this milestone needs

1. A Firebase project with an Android app registered as
   `com.near.assistant`, with the Gemini Developer API enabled via
   **Build > AI Logic**'s guided setup.
2. The downloaded `google-services.json`, base64-encoded and stored as
   the `GOOGLE_SERVICES_JSON_BASE64` GitHub repository secret — CI
   decodes it into `app/google-services.json` before building. This file
   is gitignored and never committed.
3. After your first build installs and you send a chat message, open the
   **About** screen and copy the App Check debug token shown there, then
   register it in the Firebase console under **Build > App Check > Apps
   > (NEAR) > Manage debug tokens**. Until that's done, Gemini requests
   will fail with an App Check error — this is expected, not a bug.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: install the APK, send a chat message. First time, expect an
  App Check error until the debug token is registered (see above); after
  that, NEAR should reply using the personality defined in
  `PersonalityConfig`.
