package com.near.assistant.domain.action

import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.NearAction

interface ActionExecutor {
    fun execute(action: NearAction): ActionOutcome
}
