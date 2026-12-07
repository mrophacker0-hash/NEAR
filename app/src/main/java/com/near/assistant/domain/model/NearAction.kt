package com.near.assistant.domain.model

/**
 * Structured, typed actions the Action Engine can execute (brief §15).
 * Gemini can only ever request one of these by name and arguments via
 * function calling — it never executes anything directly. None of these
 * five are in the brief's "sensitive, needs confirmation" category
 * (calls, messages, deletions, settings CHANGES, payments) since they're
 * all pure navigation, so they run immediately once validated.
 */
sealed interface NearAction {
    data class OpenApp(val appName: String) : NearAction
    data class OpenSettings(val target: String) : NearAction
    data class OpenWebsite(val url: String) : NearAction
    data class WebSearch(val query: String) : NearAction
    data class CreateAlarm(val hour: Int, val minute: Int, val label: String?) : NearAction
}

sealed interface ActionOutcome {
    data class Success(val message: String) : ActionOutcome
    data class Failure(val message: String) : ActionOutcome
}
