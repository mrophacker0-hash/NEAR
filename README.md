# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 5 — Local memory.** Builds on Milestones 1–4 with:

- A Room (SQLite) database with two tables: conversation history
  (short-term, survives app restarts) and long-term memory facts.
- Chat now loads prior history on open and saves new turns, unless
  "Save conversation history" is turned off in Security & Privacy.
- A real **Memory** screen: view/add/delete long-term facts, clear
  conversation history (with a confirmation dialog), export everything
  to a JSON file (shared via the system share sheet), import from a
  previously exported JSON file.
- A real **Security & Privacy** screen: plain-language explanation of
  what's stored and where, plus two toggles that actually gate
  behavior — save conversation history, and allow long-term memory.

**Design choice:** there is no automatic fact-extraction from
conversations. Long-term memory only ever contains what you explicitly
type into the Memory screen — this is what makes it "user-approved" by
construction, per the brief's wording, without needing a separate
approval UI for something the model guessed at.

**Known limitation:** if Chat is already open and you clear history from
the Memory screen, Chat's own list won't refresh until you navigate away
and back (or reopen the app) — live cross-screen sync is a nice-to-have
for later, not core to this milestone.

Still not implemented: device control, automation, security beyond App
Check and memory toggles — later milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: send a few chat messages, fully close and reopen the app —
  history should still be there. Add a fact in Memory, delete it, clear
  all facts, clear conversation history (confirm each dialog appears).
  Try Export (should open a share sheet with a `.json` file) and Import
  (pick that same file back) to round-trip your data. Toggle both
  switches in Security & Privacy and confirm the behavior each describes.
