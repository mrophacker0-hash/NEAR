package com.near.assistant.domain.action

import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.ContactResolution
import com.near.assistant.domain.model.NearAction

interface ActionExecutor {
    suspend fun execute(action: NearAction): ActionOutcome

    /** Resolves a contact name for a pending call — does NOT dial anything. */
    fun resolveCall(contactName: String): ContactResolution
}
