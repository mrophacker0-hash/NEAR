# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 9 — Security and authentication.** Builds on Milestones 1–8
with:

- Real BiometricPrompt integration (`androidx.biometric`, stable 1.1.0),
  gating NEAR's two genuinely sensitive actions — confirming a call, and
  clearing conversation history or long-term memory — on top of the
  existing in-app confirmation dialogs, not instead of them.
- Falls back to PIN/pattern/password if no biometric is enrolled, and
  skips the prompt entirely on devices with no secure lock screen set up
  at all, rather than permanently blocking a feature the user has no way
  to unlock.
- A 5-minute in-memory "session" window — authenticate once, further
  sensitive actions shortly after don't re-prompt.
- A new toggle in **Security & Privacy**: "Require biometric
  confirmation for sensitive actions" (on by default).

**Deliberately not implemented:** voice-based owner verification. The
brief is explicit that voice verification must never be treated as real
authentication on its own, and a half-built speaker-verification system
(proper enrollment, voice embeddings) would be a much larger, separate
project — shipping something weak and calling it security would be worse
than not having it. BiometricPrompt is the actual authentication
mechanism here.

**Also deliberately not added:** `EncryptedSharedPreferences` or similar
encryption-at-rest. NEAR doesn't store passwords, tokens, or other
secrets in its own preferences — standard Android per-app sandboxing
already protects what IS stored. That's the right point to add
encryption, not before.

Still not implemented: background monitoring, internet research
summarization, coding assistant mode, release-build optimization —
later milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device, with "Require biometric confirmation" on (the default): ask
  NEAR to call a contact, tap Call in the confirmation dialog — you
  should see your phone's own biometric/lock-screen prompt before the
  dialer opens. Try it again within 5 minutes and confirm it does NOT
  re-prompt (session window). In Memory, try "Clear conversation
  history" or "Clear all long-term memory" and confirm the same
  biometric step appears after the existing Clear dialog. Turn the
  toggle off in Security & Privacy and confirm both flows skip
  biometric and act immediately after the existing dialogs.
