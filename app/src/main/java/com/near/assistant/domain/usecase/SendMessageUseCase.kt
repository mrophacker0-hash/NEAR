package com.near.assistant.domain.usecase

import com.near.assistant.ai.AiResult
import com.near.assistant.ai.AiService
import com.near.assistant.ai.ChatMessage

/**
 * Milestone 2 keeps this a pass-through; later milestones add
 * memory-context injection and language handling here without touching
 * the ViewModel or the AI layer.
 */
class SendMessageUseCase(
    private val aiService: AiService
) {
    suspend operator fun invoke(conversation: List<ChatMessage>, systemInstruction: String): AiResult {
        return aiService.sendMessage(conversation, systemInstruction)
    }
}
