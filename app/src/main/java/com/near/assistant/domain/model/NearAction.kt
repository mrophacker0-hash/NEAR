package com.near.assistant.domain.model

/**
 * Structured, typed actions the Action Engine can execute (brief §15).
 * Gemini can only ever request one of these by name and arguments via
 * function calling — it never executes anything directly.
 *
 * PlaceCall is the one sensitive action (brief: calls need confirmation)
 * — handled specially in GeminiAiService. The five automation actions
 * (TapElement, TypeText, ScrollScreen, GoBack, ReadScreen) are gated
 * behind a master "Allow automation" toggle plus the Accessibility
 * Service actually being connected, enforced in ScreenAutomator.
 */
sealed interface NearAction {
    data class OpenApp(val appName: String) : NearAction
    data class OpenSettings(val target: String) : NearAction
    data class OpenWebsite(val url: String) : NearAction
    data class WebSearch(val query: String) : NearAction
    data class CreateAlarm(val hour: Int, val minute: Int, val label: String?) : NearAction
    data class PlaceCall(val contactName: String) : NearAction
    data class TapElement(val matchText: String) : NearAction
    data class TypeText(val text: String, val targetHint: String?) : NearAction
    data class ScrollScreen(val direction: String) : NearAction
    data object GoBack : NearAction
    data object ReadScreen : NearAction
}

sealed interface ActionOutcome {
    data class Success(val message: String) : ActionOutcome
    data class Failure(val message: String) : ActionOutcome
}

/** Result of looking up a contact name against the Contacts provider. */
sealed interface ContactResolution {
    data class Found(val name: String, val phoneNumber: String) : ContactResolution
    data class Ambiguous(val candidates: List<String>) : ContactResolution
    data object NotFound : ContactResolution
    data object PermissionMissing : ContactResolution
}

/** A call awaiting the user's explicit in-app confirmation before dialing. */
data class PendingConfirmation(
    val action: NearAction.PlaceCall,
    val contactName: String,
    val phoneNumber: String
)
