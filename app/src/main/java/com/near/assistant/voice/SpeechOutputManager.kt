package com.near.assistant.voice

import android.content.Context
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import java.util.Locale

/**
 * Thin wrapper around Android's on-device TextToSpeech. One instance is
 * owned by NearApplication and shared app-wide, since TextToSpeech is
 * expensive to initialize repeatedly.
 */
class SpeechOutputManager(context: Context) {

    private val appContext = context.applicationContext
    private var tts: TextToSpeech? = null

    private val _isReady = MutableStateFlow(false)
    val isReady: StateFlow<Boolean> = _isReady.asStateFlow()

    private val _isSpeaking = MutableStateFlow(false)
    val isSpeaking: StateFlow<Boolean> = _isSpeaking.asStateFlow()

    init {
        tts = TextToSpeech(appContext) { status ->
            _isReady.value = status == TextToSpeech.SUCCESS
            tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {
                    _isSpeaking.value = true
                }

                override fun onDone(utteranceId: String?) {
                    _isSpeaking.value = false
                }

                @Deprecated("Deprecated in Java, still the callback actually invoked pre-API 21 paths")
                override fun onError(utteranceId: String?) {
                    _isSpeaking.value = false
                }
            })
        }
    }

    fun availableVoicesForLanguage(languageTag: String): List<Voice> {
        val engine = tts ?: return emptyList()
        val locale = Locale.forLanguageTag(languageTag)
        return engine.voices
            ?.filter { it.locale.language == locale.language }
            .orEmpty()
            .sortedBy { it.name }
    }

    fun speak(text: String, rate: Float, pitch: Float, voiceName: String?, languageTag: String?) {
        val engine = tts ?: return
        engine.setSpeechRate(rate)
        engine.setPitch(pitch)

        if (languageTag != null) {
            engine.language = Locale.forLanguageTag(languageTag)
        }

        val matchedVoice = voiceName?.let { name -> engine.voices?.firstOrNull { it.name == name } }
        if (matchedVoice != null) {
            engine.voice = matchedVoice
        }

        val cleanText = stripUnspeakableContent(text)
        if (cleanText.isBlank()) return

        engine.speak(cleanText, TextToSpeech.QUEUE_FLUSH, null, "near-reply")
    }

    fun stop() {
        tts?.stop()
        _isSpeaking.value = false
    }

    fun shutdown() {
        tts?.shutdown()
        tts = null
    }

    /**
     * Avoid speaking code blocks, URLs, and raw markdown syntax — per the
     * brief's voice-output guidance. A light heuristic, not a full
     * Markdown parser.
     */
    private fun stripUnspeakableContent(text: String): String {
        val withoutCodeBlocks = text.replace(Regex("```[\\s\\S]*?```"), " code omitted ")
        val withoutInlineCode = withoutCodeBlocks.replace(Regex("`[^`]*`"), " code ")
        val withoutUrls = withoutInlineCode.replace(Regex("https?://\\S+"), " a link ")
        return withoutUrls.trim()
    }
}
