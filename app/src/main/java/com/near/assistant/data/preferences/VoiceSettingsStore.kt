package com.near.assistant.data.preferences

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.floatPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.near.assistant.core.VoiceSettings
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.voiceDataStore by preferencesDataStore(name = "near_voice_settings")

/** Persists voice output preferences across app restarts. */
class VoiceSettingsStore(private val context: Context) {
    private val autoSpeakKey = booleanPreferencesKey("auto_speak")
    private val rateKey = floatPreferencesKey("speech_rate")
    private val pitchKey = floatPreferencesKey("pitch")
    private val voiceNameKey = stringPreferencesKey("voice_name")

    val voiceSettings: Flow<VoiceSettings> = context.voiceDataStore.data.map { prefs ->
        VoiceSettings(
            autoSpeak = prefs[autoSpeakKey] ?: true,
            speechRate = prefs[rateKey] ?: 1.0f,
            pitch = prefs[pitchKey] ?: 1.0f,
            voiceName = prefs[voiceNameKey]
        )
    }

    suspend fun setAutoSpeak(enabled: Boolean) {
        context.voiceDataStore.edit { it[autoSpeakKey] = enabled }
    }

    suspend fun setSpeechRate(rate: Float) {
        context.voiceDataStore.edit { it[rateKey] = rate }
    }

    suspend fun setPitch(pitch: Float) {
        context.voiceDataStore.edit { it[pitchKey] = pitch }
    }

    suspend fun setVoiceName(name: String?) {
        context.voiceDataStore.edit { prefs ->
            if (name == null) prefs.remove(voiceNameKey) else prefs[voiceNameKey] = name
        }
    }
}
