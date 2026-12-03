# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 4 — Speech recognition & text-to-speech.** Builds on
Milestones 1–3 with:

- A mic button in Chat (push-to-talk): tap to listen, speak naturally,
  recognition auto-sends your message once you stop talking. Partial
  results show live in the input field while listening.
- NEAR speaks its replies aloud via TextToSpeech, toggleable in **Voice
  Settings**, with speech-rate and pitch sliders and a voice picker.
- A visible "Stop speaking" button appears whenever NEAR is talking.
- Starting a new listen session always stops any ongoing speech first —
  NEAR never picks up its own voice as a new command.
- NEAR's detected reply language (Milestone 3's on-device detector) is
  passed to TextToSpeech so playback locale roughly matches the reply.

**Scope decision, per the brief:** this is foreground, push-to-talk only.
No background listening, no wake word ("Hey NEAR"), no foreground
service — those are explicitly later concerns, and the brief is clear
that faking always-on listening with a permanently running
SpeechRecognizer is not acceptable.

Still not implemented: persistent conversation memory, device control,
automation, security beyond App Check — later milestones.

## Permissions this milestone adds

- `RECORD_AUDIO` — requested at runtime, only when the mic button is
  first tapped (not at install, not preemptively).

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: tap the mic icon, grant the microphone permission when
  asked, speak a message — it should transcribe live and auto-send when
  you stop talking. NEAR's reply should play aloud (toggle this off in
  Voice Settings if you'd rather it stayed silent). Try the Stop-speaking
  button mid-reply, and try adjusting rate/pitch/voice in Voice Settings.
