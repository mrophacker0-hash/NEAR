package com.near.assistant.domain.action

import com.near.assistant.domain.model.NearAction

/** Returns null if the action is valid, or an error message if not. */
object ActionValidator {

    private val ALLOWED_SETTINGS_TARGETS = setOf(
        "wifi", "bluetooth", "display", "sound", "battery", "location", "app_settings"
    )
    private val ALLOWED_SCROLL_DIRECTIONS = setOf("up", "down", "left", "right")

    fun validate(action: NearAction): String? = when (action) {
        is NearAction.OpenApp ->
            if (action.appName.isBlank()) "No app name given." else null
        is NearAction.OpenSettings ->
            if (action.target !in ALLOWED_SETTINGS_TARGETS) {
                "Unknown settings target: ${action.target}"
            } else {
                null
            }
        is NearAction.OpenWebsite ->
            if (action.url.isBlank()) "No URL given." else null
        is NearAction.WebSearch ->
            if (action.query.isBlank()) "No search query given." else null
        is NearAction.CreateAlarm -> when {
            action.hour !in 0..23 -> "Hour must be between 0 and 23."
            action.minute !in 0..59 -> "Minute must be between 0 and 59."
            else -> null
        }
        is NearAction.PlaceCall ->
            if (action.contactName.isBlank()) "No contact name given." else null
        is NearAction.TapElement ->
            if (action.matchText.isBlank()) "No element text given." else null
        is NearAction.TypeText ->
            if (action.text.isBlank()) "No text given to type." else null
        is NearAction.ScrollScreen ->
            if (action.direction !in ALLOWED_SCROLL_DIRECTIONS) {
                "Direction must be up, down, left, or right."
            } else {
                null
            }
        NearAction.GoBack -> null
        NearAction.ReadScreen -> null
    }
}
