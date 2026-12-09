package com.near.assistant.automation

import com.near.assistant.accessibility.NearAccessibilityService
import com.near.assistant.data.preferences.AutomationPreferences
import com.near.assistant.data.repository.AutomationLogRepository
import com.near.assistant.domain.model.ActionOutcome

/**
 * Orchestrates screen automation: gates every call behind the user's
 * automation toggle (off by default), checks the Accessibility Service
 * is actually connected (only enableable manually in system Settings —
 * see the Automation screen), delegates the real work to
 * NearAccessibilityService, and logs every attempt (brief: "Action
 * history"). Never claims success when nothing could be found to act on.
 */
class ScreenAutomator(
    private val automationPreferences: AutomationPreferences,
    private val automationLogRepository: AutomationLogRepository
) {
    private fun gate(): ActionOutcome? {
        if (!automationPreferences.isEnabled()) {
            return ActionOutcome.Failure(
                "Automation is turned off. Enable it on the Automation screen first."
            )
        }
        if (NearAccessibilityService.instance == null) {
            return ActionOutcome.Failure(
                "NEAR's Accessibility Service isn't enabled in system Settings. " +
                    "Enable it from the Automation screen, then try again."
            )
        }
        return null
    }

    suspend fun tap(matchText: String): ActionOutcome {
        gate()?.let { return logAndReturn("Tap \"$matchText\"", it) }
        val success = NearAccessibilityService.instance?.tapNode(matchText) ?: false
        val outcome = if (success) {
            ActionOutcome.Success("Tapped \"$matchText\".")
        } else {
            ActionOutcome.Failure("Couldn't find or tap anything matching \"$matchText\" on screen.")
        }
        return logAndReturn("Tap \"$matchText\"", outcome)
    }

    suspend fun typeText(text: String, targetHint: String?): ActionOutcome {
        gate()?.let { return logAndReturn("Type \"$text\"", it) }
        val success = NearAccessibilityService.instance?.typeIntoFocusedOrHinted(text, targetHint) ?: false
        val outcome = if (success) {
            ActionOutcome.Success("Typed \"$text\".")
        } else {
            ActionOutcome.Failure("Couldn't find a text field to type into.")
        }
        return logAndReturn("Type \"$text\"", outcome)
    }

    suspend fun scroll(direction: String): ActionOutcome {
        gate()?.let { return logAndReturn("Scroll $direction", it) }
        val success = NearAccessibilityService.instance?.scrollScreen(direction) ?: false
        val outcome = if (success) {
            ActionOutcome.Success("Scrolled $direction.")
        } else {
            ActionOutcome.Failure("Couldn't find a scrollable area on this screen.")
        }
        return logAndReturn("Scroll $direction", outcome)
    }

    suspend fun goBack(): ActionOutcome {
        gate()?.let { return logAndReturn("Go back", it) }
        val success = NearAccessibilityService.instance?.goBack() ?: false
        val outcome = if (success) {
            ActionOutcome.Success("Went back.")
        } else {
            ActionOutcome.Failure("Couldn't go back.")
        }
        return logAndReturn("Go back", outcome)
    }

    suspend fun readScreen(): ActionOutcome {
        gate()?.let { return logAndReturn("Read screen", it) }
        val summary = NearAccessibilityService.instance?.readScreenSummary()
            ?: return logAndReturn("Read screen", ActionOutcome.Failure("Couldn't read the screen."))
        return logAndReturn("Read screen", ActionOutcome.Success(summary))
    }

    private suspend fun logAndReturn(description: String, outcome: ActionOutcome): ActionOutcome {
        automationLogRepository.log(description, outcome is ActionOutcome.Success)
        return outcome
    }
}
