package com.near.assistant.core

import com.google.mlkit.nl.languageid.LanguageIdentification
import kotlinx.coroutines.tasks.await

/**
 * Best-effort, on-device language detection via ML Kit's bundled model.
 * Reliable for native scripts (Bengali, Devanagari, Latin) and for
 * Romanized Hindi; ML Kit does NOT support Romanized Bangla ("Banglish")
 * detection, so multilingual support doesn't rely on this alone — the
 * system instruction separately asks Gemini to mirror the user's
 * language. This detector is applied to NEAR's own replies as groundwork
 * for picking a matching TTS voice in Milestone 4.
 */
object LanguageDetector {
    private val identifier by lazy { LanguageIdentification.getClient() }

    /** Returns a BCP-47 tag, or null if ML Kit couldn't confidently identify one. */
    suspend fun detect(text: String): String? {
        return try {
            val languageTag = identifier.identifyLanguage(text).await()
            if (languageTag == "und") null else languageTag
        } catch (e: Exception) {
            null
        }
    }
}
