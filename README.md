# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 3 — Multilingual chat.** Builds on Milestones 1–2 with:

- A language preference (Auto-detect / English / Bangla / Hindi), set
  from **AI Settings**, persisted across restarts via DataStore.
- The preference is folded into NEAR's system instruction on every
  message: AUTO asks Gemini to mirror whatever language/script the user
  writes in (including Romanized Bangla/Hindi and mixed-language
  messages); the others pin a fixed reply language.
- On-device language detection (ML Kit, bundled model) applied to NEAR's
  own replies, shown under each reply in Chat — groundwork for picking a
  matching TTS voice in Milestone 4.
- **Bug fix from Milestone 2:** the Gemini model was being built once
  with a fixed system instruction and reused — harmless while the
  instruction never changed, but it would have silently ignored language
  switching. The model is now built fresh per request using the actual
  instruction passed in.

**Known limitation:** ML Kit's on-device detector does not support
Romanized Bangla ("Banglish") detection — only native-script Bengali,
Devanagari, and Romanized Hindi. Multilingual support doesn't depend on
the detector catching this case; Gemini's own language-mirroring handles
it instead.

Still not implemented: voice I/O, persistent conversation memory, device
control, automation, security beyond App Check — all later milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: set a language in AI Settings, go to Chat, send a message —
  NEAR should reply in that language regardless of what you typed. Set it
  to Auto-detect and try writing in Bengali script, Devanagari, English,
  or Romanized Hindi — NEAR should mirror it. Each of NEAR's replies
  shows a "Detected: <code>" line underneath from the on-device detector.
