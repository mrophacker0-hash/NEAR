# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 8 — Accessibility-based screen automation.** Builds on
Milestones 1–7 with:

- `NearAccessibilityService`: reads the current screen's node tree and
  can tap an element by visible text, type into a field, scroll a
  standard scrollable container, and press Back. Must be enabled
  manually in system Settings — no app can self-enable Accessibility
  access, by Android design.
- Five new Action Engine actions (`read_screen`, `tap_element`,
  `type_text`, `scroll_screen`, `go_back`), each gated behind a master
  "Allow automation" toggle (off by default) **and** the Accessibility
  Service actually being connected.
- `GeminiAiService` now chains up to 6 function calls per message
  instead of just one, so compound requests like "open YouTube and
  search for cat videos" can complete as a single ask — bounded so it
  can't run away, and it still stops immediately (no auto-continuing)
  the moment a sensitive action like calling needs confirmation.
- A real **Automation** screen: the master toggle, Accessibility Service
  connection status with a direct link to enable it, and a persisted
  action history log.

**Honest limitations (brief's own caution, taken seriously):**
- Secure screens, banking apps, games, and apps with anti-automation
  protections can and do block this. NEAR reports failure rather than
  pretending something worked.
- Scrolling only works via the standard accessibility scroll action on
  normal scrollable containers — no gesture-based swipe fallback this
  milestone, so custom-rendered content without a scroll action won't
  respond.
- Still no background/always-on automation and no wake word — every
  action here is still triggered by an explicit chat message.

Still not implemented: security beyond App Check/memory/automation
toggles, background monitoring, internet research summarization, coding
assistant mode — later milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: go to the **Automation** screen, turn on "Allow
  automation", tap "Open Accessibility Settings", find NEAR in the list,
  and enable it there (Android will warn you about the permissions this
  grants — that's normal for any accessibility service). Come back to
  NEAR and tap Refresh to confirm it shows "Connected". Then in Chat try
  "open Chrome and search for today's weather" — NEAR should open Chrome,
  read the screen, and type into the search bar. Check the Automation
  screen's action history afterward to see each step logged. Try turning
  the master toggle off and confirm automation actions fail cleanly with
  a clear message instead of silently doing nothing.
