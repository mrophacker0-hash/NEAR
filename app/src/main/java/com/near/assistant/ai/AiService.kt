package com.near.assistant.ai

import com.near.assistant.domain.model.PendingConfirmation

/**
 * NEAR's runtime AI is Gemini (via Firebase AI Logic) unless another
 * provider is explicitly configured — this interface is what keeps that
 * swappable (brief §4: "Create an AI service interface so another
 * provider could be integrated in the future.").
 */
interface AiService {
    /**
     * [conversation] includes the latest user turn as its final element.
     * Implementations decide how to turn this into their backend's
     * request shape.
     */
    suspend fun sendMessage(conversation: List<ChatMessage>, systemInstruction: String): AiResult
}

data class ChatMessage(
    val role: Role,
    val text: String,
    /** Best-effort ML Kit detection of this message's language, MODEL replies only. */
    val detectedLanguage: String? = null
) {
    enum class Role { USER, MODEL }
}

sealed interface AiResult {
    data class Success(val text: String) : AiResult
    data class Failure(val message: String) : AiResult
    /** A sensitive action (currently: calling) needs the user's explicit confirmation before it runs. */
    data class ConfirmationRequired(val pending: PendingConfirmation) : AiResult
}
