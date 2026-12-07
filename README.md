# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 6 — Android intents & app launching.** Builds on Milestones
1–5 with a real Action Engine (brief §15):

- Gemini uses real function calling (not text parsing) to request one of
  five actions: open an app by name, open a system settings screen
  (Wi-Fi, Bluetooth, display, sound, battery, location, app settings),
  open a website, run a web search, or open the Clock app's alarm screen
  pre-filled with a time.
- Every request goes through `ActionValidator` before `ActionExecutor`
  runs it — Gemini can only ever ask, never execute directly. The
  outcome is fed back to Gemini so it gives an honest confirmation
  (including saying plainly when something failed).
- None of these five actions are in the brief's "needs confirmation"
  category (that's calls, messages, deletions, settings changes,
  payments) since they're pure navigation — but the validator/executor
  split is already there, ready for when sensitive actions need a
  confirmation gate in a later milestone.
- A real **Device Control** screen: installed-app list with refresh, and
  quick-settings shortcut buttons, as a manual alternative to asking
  Chat.

**Important manifest change:** added a `<queries>` declaration for
MAIN/LAUNCHER intents — since Android 11, apps can't see other installed
apps via PackageManager without this, which would have silently broken
app listing/launching on real devices.

Still not implemented: contacts/calls, screen automation, security
beyond App Check and memory toggles, background monitoring — later
milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device, in Chat, try: "open Chrome", "open Wi-Fi settings", "search
  for the weather today", "open github.com", "set an alarm for 7:30am".
  Each should actually open the target app/screen and NEAR should
  confirm what it did in its reply. Try an app name that doesn't exist
  and confirm NEAR says it couldn't find it rather than pretending it
  worked. Also check the **Device Control** screen's app list and quick
  settings buttons.
