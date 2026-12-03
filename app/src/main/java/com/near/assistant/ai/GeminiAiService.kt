package com.near.assistant.ai

import com.google.firebase.Firebase
import com.google.firebase.ai.ai
import com.google.firebase.ai.type.Content
import com.google.firebase.ai.type.GenerativeBackend
import com.google.firebase.ai.type.content
import kotlinx.coroutines.CancellationException

/**
 * Talks to Gemini through Firebase AI Logic (Gemini Developer API
 * backend). This SDK is new and its API surface may shift — verify
 * against https://firebase.google.com/docs/ai-logic if a future release
 * renames something here.
 *
 * Milestone 3 fix: the model is now built fresh on every call using the
 * systemInstruction actually passed in, instead of a `by lazy` model
 * built once with a fixed instruction (a Milestone 2 bug — harmless
 * while the instruction never changed, but it would have silently
 * ignored the user's language preference otherwise).
 */
class GeminiAiService : AiService {

    override suspend fun sendMessage(
        conversation: List<ChatMessage>,
        systemInstruction: String
    ): AiResult {
        if (conversation.isEmpty()) return AiResult.Failure("Nothing to send.")

        return try {
            val model = Firebase.ai(backend = GenerativeBackend.googleAI())
                .generativeModel(
                    modelName = MODEL_NAME,
                    systemInstruction = content { text(systemInstruction) }
                )

            val history: List<Content> = conversation.dropLast(1).map { it.toFirebaseContent() }
            val latestUserMessage = conversation.last().text

            val chat = model.startChat(history = history)
            val response = chat.sendMessage(latestUserMessage)
            val text = response.text

            if (text.isNullOrBlank()) {
                AiResult.Failure("NEAR didn't return a response. Try again.")
            } else {
                AiResult.Success(text)
            }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            AiResult.Failure(e.message ?: "Something went wrong reaching Gemini.")
        }
    }

    private fun ChatMessage.toFirebaseContent(): Content {
        val messageText = text
        val firebaseRole = when (role) {
            ChatMessage.Role.USER -> "user"
            ChatMessage.Role.MODEL -> "model"
        }
        return content(role = firebaseRole) { text(messageText) }
    }

    private companion object {
        // Stable as of late 2026 — check
        // https://firebase.google.com/docs/ai-logic/models for newer
        // stable Gemini 3.x releases before relying on this long-term.
        const val MODEL_NAME = "gemini-3.5-flash-lite"
    }
}
