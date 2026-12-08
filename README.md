# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 7 — Contacts and calling workflow.** Builds on Milestones
1–6 with:

- Contact search via `READ_CONTACTS` (dangerous, runtime-requested).
  Duplicate names are resolved conversationally — Gemini gets the
  candidate list and asks the user which one, rather than a separate
  picker screen.
- Calling is genuinely confirmation-gated now (the first sensitive
  action per the brief): NEAR resolves the contact, then shows an
  in-app Confirm/Cancel dialog with the resolved name and number before
  anything happens. Confirming opens the system dialer pre-filled
  (`ACTION_DIAL`) — NEAR never dials directly (`ACTION_CALL`), so no
  `CALL_PHONE` permission is requested at all. The user still has to tap
  Call themselves in the dialer: two confirmation layers, not one.
- A real **Permissions** screen: Microphone and Contacts grant status
  with Grant buttons, serving as a dashboard rather than only surfacing
  permission needs mid-conversation.

Still not implemented: screen automation/accessibility, security beyond
App Check and memory toggles, background monitoring — later milestones.

## Permissions this milestone adds

- `READ_CONTACTS` — requested at runtime, used only for contact search.
- Deliberately NOT added: `CALL_PHONE`. Calling always goes through the
  system dialer (`ACTION_DIAL`), which needs no dangerous permission.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: grant Contacts permission (via Permissions screen or when
  prompted), then in Chat try "call mom" (or any contact name) — NEAR
  should resolve it and show a Confirm/Cancel dialog with the actual
  name and number. Confirming should open the dialer pre-filled; you
  still have to tap Call yourself. Try a name matching multiple contacts
  and confirm NEAR asks which one. Try a name matching none and confirm
  NEAR says so plainly.
