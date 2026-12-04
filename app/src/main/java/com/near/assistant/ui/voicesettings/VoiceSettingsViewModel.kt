package com.near.assistant.ui.voicesettings

import android.app.Application
import android.speech.tts.Voice
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.NearApplication
import com.near.assistant.core.VoiceSettings
import com.near.assistant.data.preferences.VoiceSettingsStore
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import java.util.Locale

class VoiceSettingsViewModel(application: Application) : AndroidViewModel(application) {
    private val store = VoiceSettingsStore(application)
    private val speechOutputManager = (application as NearApplication).speechOutputManager

    val voiceSettings: StateFlow<VoiceSettings> = store.voiceSettings
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), VoiceSettings())

    private val _availableVoices = MutableStateFlow<List<Voice>>(emptyList())
    val availableVoices: StateFlow<List<Voice>> = _availableVoices.asStateFlow()

    init {
        viewModelScope.launch {
            speechOutputManager.isReady.collect { ready ->
                if (ready) {
                    _availableVoices.value = speechOutputManager
                        .availableVoicesForLanguage(Locale.getDefault().toLanguageTag())
                        .take(15)
                }
            }
        }
    }

    fun setAutoSpeak(enabled: Boolean) {
        viewModelScope.launch { store.setAutoSpeak(enabled) }
    }

    fun setSpeechRate(rate: Float) {
        viewModelScope.launch { store.setSpeechRate(rate) }
    }

    fun setPitch(pitch: Float) {
        viewModelScope.launch { store.setPitch(pitch) }
    }

    fun setVoiceName(name: String?) {
        viewModelScope.launch { store.setVoiceName(name) }
    }

    /** Immediately speaks a short sample using the given voice, so the user can audition it. */
    fun previewVoice(voiceName: String?) {
        val settings = voiceSettings.value
        speechOutputManager.speak(
            text = "Hello, I'm NEAR. This is how I'll sound.",
            rate = settings.speechRate,
            pitch = settings.pitch,
            voiceName = voiceName,
            languageTag = null
        )
    }
}
