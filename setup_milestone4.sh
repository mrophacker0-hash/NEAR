#!/usr/bin/env bash
# ============================================================================
# NEAR — Milestone 4 setup script
#
# Run this INSIDE your existing ~/NEAR repo:
#   cd ~/NEAR
#   bash setup_milestone4.sh
#   git add .
#   git commit -m "Milestone 4: speech recognition and text-to-speech"
#   git push
#
# What this adds: a mic button in Chat using Android's on-device
# SpeechRecognizer (push-to-talk — tap to listen, speech auto-sends when
# you stop talking), NEAR speaking its replies aloud via TextToSpeech
# (toggleable, with rate/pitch/voice controls in a real Voice Settings
# screen), and a stop-speaking button. NEAR's detected reply language
# (from Milestone 3's LanguageDetector) is used to pick a matching TTS
# locale/voice where possible.
#
# Scope decision, per the brief: this is FOREGROUND, PUSH-TO-TALK ONLY.
# No background listening, no wake word, no foreground service — those
# are explicitly later milestones, and the brief is clear that faking
# always-on listening with a permanently running SpeechRecognizer is not
# acceptable. Starting a new listen session always stops any TTS
# playback first, so NEAR never hears itself.
# ============================================================================
set -euo pipefail

if [ ! -f "settings.gradle.kts" ]; then
  echo "This doesn't look like the NEAR repo root (no settings.gradle.kts found)."
  echo "cd into ~/NEAR first."
  exit 1
fi

echo "Applying Milestone 4 changes..."

mkdir -p app/src/main/java/com/near/assistant/voice

# ----------------------------------------------------------------------------
# Version catalog — add material-icons-extended (Mic/MicOff/Stop icons
# aren't in the small default icon set)
# ----------------------------------------------------------------------------
cat > gradle/libs.versions.toml << 'EOF'
[versions]
agp = "8.6.1"
kotlin = "2.0.21"
coreKtx = "1.13.1"
lifecycle = "2.8.6"
activityCompose = "1.9.3"
composeBom = "2024.10.01"
navigationCompose = "2.8.3"
junit = "4.13.2"
androidxJunit = "1.2.1"
espresso = "3.6.1"
firebaseBom = "34.14.1"
googleServicesPlugin = "4.4.2"
mlkitLanguageId = "17.0.6"
datastorePreferences = "1.1.1"
coroutinesPlayServices = "1.9.0"

[libraries]
androidx-core-ktx = { group = "androidx.core", name = "core-ktx", version.ref = "coreKtx" }
androidx-lifecycle-runtime-ktx = { group = "androidx.lifecycle", name = "lifecycle-runtime-ktx", version.ref = "lifecycle" }
androidx-lifecycle-viewmodel-compose = { group = "androidx.lifecycle", name = "lifecycle-viewmodel-compose", version.ref = "lifecycle" }
androidx-activity-compose = { group = "androidx.activity", name = "activity-compose", version.ref = "activityCompose" }
androidx-compose-bom = { group = "androidx.compose", name = "compose-bom", version.ref = "composeBom" }
androidx-ui = { group = "androidx.compose.ui", name = "ui" }
androidx-ui-graphics = { group = "androidx.compose.ui", name = "ui-graphics" }
androidx-ui-tooling = { group = "androidx.compose.ui", name = "ui-tooling" }
androidx-ui-tooling-preview = { group = "androidx.compose.ui", name = "ui-tooling-preview" }
androidx-material3 = { group = "androidx.compose.material3", name = "material3" }
androidx-material-icons-extended = { group = "androidx.compose.material", name = "material-icons-extended" }
androidx-navigation-compose = { group = "androidx.navigation", name = "navigation-compose", version.ref = "navigationCompose" }
junit = { group = "junit", name = "junit", version.ref = "junit" }
androidx-junit = { group = "androidx.test.ext", name = "junit", version.ref = "androidxJunit" }
androidx-espresso-core = { group = "androidx.test.espresso", name = "espresso-core", version.ref = "espresso" }
androidx-ui-test-junit4 = { group = "androidx.compose.ui", name = "ui-test-junit4" }
androidx-ui-test-manifest = { group = "androidx.compose.ui", name = "ui-test-manifest" }
firebase-bom = { group = "com.google.firebase", name = "firebase-bom", version.ref = "firebaseBom" }
firebase-ai = { group = "com.google.firebase", name = "firebase-ai" }
firebase-appcheck = { group = "com.google.firebase", name = "firebase-appcheck" }
firebase-appcheck-playintegrity = { group = "com.google.firebase", name = "firebase-appcheck-playintegrity" }
firebase-appcheck-debug = { group = "com.google.firebase", name = "firebase-appcheck-debug" }
mlkit-language-id = { group = "com.google.mlkit", name = "language-id", version.ref = "mlkitLanguageId" }
androidx-datastore-preferences = { group = "androidx.datastore", name = "datastore-preferences", version.ref = "datastorePreferences" }
kotlinx-coroutines-play-services = { group = "org.jetbrains.kotlinx", name = "kotlinx-coroutines-play-services", version.ref = "coroutinesPlayServices" }

[plugins]
android-application = { id = "com.android.application", version.ref = "agp" }
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
kotlin-compose = { id = "org.jetbrains.kotlin.plugin.compose", version.ref = "kotlin" }
google-services = { id = "com.google.gms.google-services", version.ref = "googleServicesPlugin" }
EOF

# ----------------------------------------------------------------------------
# App build file — add material-icons-extended
# ----------------------------------------------------------------------------
cat > app/build.gradle.kts << 'EOF'
plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.google.services)
}

android {
    namespace = "com.near.assistant"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.near.assistant"
        minSdk = 26
        targetSdk = 35
        versionCode = 4
        versionName = "0.4.0-milestone4"

        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.ui)
    implementation(libs.androidx.ui.graphics)
    implementation(libs.androidx.ui.tooling.preview)
    implementation(libs.androidx.material3)
    implementation(libs.androidx.material.icons.extended)
    implementation(libs.androidx.navigation.compose)

    implementation(platform(libs.firebase.bom))
    implementation(libs.firebase.ai)
    implementation(libs.firebase.appcheck)
    implementation(libs.firebase.appcheck.playintegrity)
    debugImplementation(libs.firebase.appcheck.debug)

    implementation(libs.mlkit.language.id)
    implementation(libs.androidx.datastore.preferences)
    implementation(libs.kotlinx.coroutines.play.services)

    testImplementation(libs.junit)

    androidTestImplementation(libs.androidx.junit)
    androidTestImplementation(libs.androidx.espresso.core)
    androidTestImplementation(platform(libs.androidx.compose.bom))
    androidTestImplementation(libs.androidx.ui.test.junit4)

    debugImplementation(libs.androidx.ui.tooling)
    debugImplementation(libs.androidx.ui.test.manifest)
}
EOF

# ----------------------------------------------------------------------------
# Manifest — add RECORD_AUDIO
# ----------------------------------------------------------------------------
cat > app/src/main/AndroidManifest.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    <uses-permission android:name="android.permission.RECORD_AUDIO" />

    <application
        android:name=".NearApplication"
        android:allowBackup="true"
        android:dataExtractionRules="@xml/data_extraction_rules"
        android:fullBackupContent="@xml/backup_rules"
        android:icon="@mipmap/ic_launcher"
        android:roundIcon="@mipmap/ic_launcher_round"
        android:label="@string/app_name"
        android:theme="@style/Theme.NearAssistant"
        android:supportsRtl="true">

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:theme="@style/Theme.NearAssistant">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>

    </application>

</manifest>
EOF

# ----------------------------------------------------------------------------
# Application class — now also owns the shared TextToSpeech instance
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/NearApplication.kt << 'EOF'
package com.near.assistant

import android.app.Application
import com.google.firebase.Firebase
import com.google.firebase.appcheck.appCheck
import com.google.firebase.appcheck.debug.DebugAppCheckProviderFactory
import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory
import com.google.firebase.initialize
import com.near.assistant.voice.SpeechOutputManager

/**
 * Application entry point. Owns the single shared SpeechOutputManager
 * (TextToSpeech is expensive to initialize, so it's created once here
 * rather than per-screen) alongside Firebase initialization.
 */
class NearApplication : Application() {

    lateinit var speechOutputManager: SpeechOutputManager
        private set

    override fun onCreate() {
        super.onCreate()
        Firebase.initialize(context = this)
        Firebase.appCheck.installAppCheckProviderFactory(
            if (BuildConfig.DEBUG) {
                DebugAppCheckProviderFactory.getInstance()
            } else {
                PlayIntegrityAppCheckProviderFactory.getInstance()
            }
        )
        speechOutputManager = SpeechOutputManager(this)
    }
}
EOF

# ----------------------------------------------------------------------------
# Voice layer — speech input (SpeechRecognizer wrapper)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/voice/SpeechInputManager.kt << 'EOF'
package com.near.assistant.voice

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import kotlinx.coroutines.channels.awaitClose
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.callbackFlow

sealed interface SpeechInputEvent {
    data object ReadyForSpeech : SpeechInputEvent
    data object BeginningOfSpeech : SpeechInputEvent
    data class PartialResult(val text: String) : SpeechInputEvent
    data class FinalResult(val text: String) : SpeechInputEvent
    data class Error(val message: String) : SpeechInputEvent
    data object EndOfSpeech : SpeechInputEvent
}

/**
 * Thin wrapper around Android's on-device SpeechRecognizer. Foreground,
 * push-to-talk only for Milestone 4 — per the brief, background/wake-word
 * listening is a separate, later concern and must not be faked with a
 * permanently running SpeechRecognizer. A new recognizer is created per
 * listen() call and torn down when the Flow is cancelled.
 */
class SpeechInputManager(private val context: Context) {

    fun listen(languageTag: String? = null): Flow<SpeechInputEvent> = callbackFlow {
        if (!SpeechRecognizer.isRecognitionAvailable(context)) {
            trySend(SpeechInputEvent.Error("Speech recognition isn't available on this device."))
            close()
            return@callbackFlow
        }

        val recognizer = SpeechRecognizer.createSpeechRecognizer(context)
        val listener = object : RecognitionListener {
            override fun onReadyForSpeech(params: Bundle?) {
                trySend(SpeechInputEvent.ReadyForSpeech)
            }

            override fun onBeginningOfSpeech() {
                trySend(SpeechInputEvent.BeginningOfSpeech)
            }

            override fun onRmsChanged(rmsdB: Float) {}

            override fun onBufferReceived(buffer: ByteArray?) {}

            override fun onEndOfSpeech() {
                trySend(SpeechInputEvent.EndOfSpeech)
            }

            override fun onError(error: Int) {
                trySend(SpeechInputEvent.Error(errorMessage(error)))
                close()
            }

            override fun onResults(results: Bundle?) {
                val text = results
                    ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?.firstOrNull()
                    .orEmpty()
                trySend(SpeechInputEvent.FinalResult(text))
                close()
            }

            override fun onPartialResults(partialResults: Bundle?) {
                val text = partialResults
                    ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    ?.firstOrNull()
                    .orEmpty()
                if (text.isNotBlank()) {
                    trySend(SpeechInputEvent.PartialResult(text))
                }
            }

            override fun onEvent(eventType: Int, params: Bundle?) {}
        }

        recognizer.setRecognitionListener(listener)

        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, context.packageName)
            if (languageTag != null) {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, languageTag)
            }
        }

        recognizer.startListening(intent)

        awaitClose {
            recognizer.stopListening()
            recognizer.destroy()
        }
    }

    private fun errorMessage(error: Int): String = when (error) {
        SpeechRecognizer.ERROR_AUDIO -> "Audio recording error."
        SpeechRecognizer.ERROR_CLIENT -> "Client-side error."
        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Microphone permission is required."
        SpeechRecognizer.ERROR_NETWORK -> "Network error."
        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network timeout."
        SpeechRecognizer.ERROR_NO_MATCH -> "Didn't catch that — try again."
        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Recognizer is busy."
        SpeechRecognizer.ERROR_SERVER -> "Server error."
        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech detected."
        else -> "Unknown speech recognition error."
    }
}
EOF

# ----------------------------------------------------------------------------
# Voice layer — speech output (TextToSpeech wrapper), shared singleton
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/voice/SpeechOutputManager.kt << 'EOF'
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
EOF

# ----------------------------------------------------------------------------
# Core — voice settings model
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/core/VoiceSettings.kt << 'EOF'
package com.near.assistant.core

data class VoiceSettings(
    val autoSpeak: Boolean = true,
    val speechRate: Float = 1.0f,
    val pitch: Float = 1.0f,
    val voiceName: String? = null
)
EOF

# ----------------------------------------------------------------------------
# Data layer — DataStore-backed voice settings
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/preferences/VoiceSettingsStore.kt << 'EOF'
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
EOF

# ----------------------------------------------------------------------------
# Chat ViewModel — wires in mic input and spoken output
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/chat/ChatViewModel.kt << 'EOF'
package com.near.assistant.ui.chat

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.NearApplication
import com.near.assistant.ai.AiResult
import com.near.assistant.ai.ChatMessage
import com.near.assistant.ai.GeminiAiService
import com.near.assistant.core.LanguageDetector
import com.near.assistant.core.LanguagePreference
import com.near.assistant.core.PersonalityConfig
import com.near.assistant.data.preferences.LanguagePreferenceStore
import com.near.assistant.data.preferences.VoiceSettingsStore
import com.near.assistant.domain.usecase.SendMessageUseCase
import com.near.assistant.voice.SpeechInputEvent
import com.near.assistant.voice.SpeechInputManager
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class ChatUiState(
    val messages: List<ChatMessage> = emptyList(),
    val input: String = "",
    val isSending: Boolean = false,
    val isListening: Boolean = false,
    val errorMessage: String? = null
)

/**
 * Milestone 4: mic input (push-to-talk, auto-sends on final recognition
 * result) and spoken replies. Starting to listen always stops any
 * ongoing TTS playback first, so NEAR never picks up its own voice as a
 * new command. The reply's detected language (Milestone 3) is passed to
 * TextToSpeech so playback locale roughly matches the reply's language
 * where ML Kit could tell.
 */
class ChatViewModel @JvmOverloads constructor(
    application: Application,
    private val sendMessageUseCase: SendMessageUseCase = SendMessageUseCase(GeminiAiService())
) : AndroidViewModel(application) {

    private val languagePreferenceStore = LanguagePreferenceStore(application)
    private val languagePreference: StateFlow<LanguagePreference> = languagePreferenceStore.languagePreference
        .stateIn(viewModelScope, SharingStarted.Eagerly, LanguagePreference.AUTO)

    private val voiceSettingsStore = VoiceSettingsStore(application)
    private val voiceSettings = voiceSettingsStore.voiceSettings
        .stateIn(viewModelScope, SharingStarted.Eagerly, com.near.assistant.core.VoiceSettings())

    private val speechInputManager = SpeechInputManager(application)
    private val speechOutputManager = (application as NearApplication).speechOutputManager
    val isSpeaking: StateFlow<Boolean> = speechOutputManager.isSpeaking

    private var listenJob: Job? = null

    private val _uiState = MutableStateFlow(ChatUiState())
    val uiState: StateFlow<ChatUiState> = _uiState.asStateFlow()

    fun onInputChanged(newValue: String) {
        _uiState.update { it.copy(input = newValue, errorMessage = null) }
    }

    fun toggleListening() {
        if (_uiState.value.isListening) stopListening() else startListening()
    }

    private fun startListening() {
        if (_uiState.value.isListening) return
        speechOutputManager.stop()
        _uiState.update { it.copy(isListening = true, errorMessage = null) }

        listenJob = viewModelScope.launch {
            speechInputManager.listen().collect { event ->
                when (event) {
                    is SpeechInputEvent.PartialResult ->
                        _uiState.update { it.copy(input = event.text) }
                    is SpeechInputEvent.FinalResult -> {
                        _uiState.update { it.copy(input = event.text, isListening = false) }
                        if (event.text.isNotBlank()) sendMessage()
                    }
                    is SpeechInputEvent.Error ->
                        _uiState.update { it.copy(isListening = false, errorMessage = event.message) }
                    SpeechInputEvent.EndOfSpeech ->
                        _uiState.update { it.copy(isListening = false) }
                    else -> Unit
                }
            }
        }
    }

    private fun stopListening() {
        listenJob?.cancel()
        listenJob = null
        _uiState.update { it.copy(isListening = false) }
    }

    fun stopSpeaking() {
        speechOutputManager.stop()
    }

    fun sendMessage() {
        val text = _uiState.value.input.trim()
        if (text.isEmpty() || _uiState.value.isSending) return

        val userMessage = ChatMessage(role = ChatMessage.Role.USER, text = text)
        _uiState.update {
            it.copy(
                messages = it.messages + userMessage,
                input = "",
                isSending = true,
                errorMessage = null
            )
        }

        viewModelScope.launch {
            val conversation = _uiState.value.messages
            val systemInstruction = PersonalityConfig.systemInstructionFor(languagePreference.value)
            when (val result = sendMessageUseCase(conversation, systemInstruction)) {
                is AiResult.Success -> {
                    val detected = LanguageDetector.detect(result.text)
                    val reply = ChatMessage(
                        role = ChatMessage.Role.MODEL,
                        text = result.text,
                        detectedLanguage = detected
                    )
                    _uiState.update { it.copy(messages = it.messages + reply, isSending = false) }

                    val settings = voiceSettings.value
                    if (settings.autoSpeak) {
                        speechOutputManager.speak(
                            text = result.text,
                            rate = settings.speechRate,
                            pitch = settings.pitch,
                            voiceName = settings.voiceName,
                            languageTag = detected
                        )
                    }
                }
                is AiResult.Failure -> {
                    _uiState.update { it.copy(isSending = false, errorMessage = result.message) }
                }
            }
        }
    }

    override fun onCleared() {
        super.onCleared()
        listenJob?.cancel()
    }
}
EOF

# ----------------------------------------------------------------------------
# Chat screen — mic button, listening indicator, stop-speaking button
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/chat/ChatScreen.kt << 'EOF'
package com.near.assistant.ui.chat

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.weight
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MicOff
import androidx.compose.material.icons.filled.Send
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import androidx.lifecycle.viewmodel.compose.viewModel
import com.near.assistant.ai.ChatMessage

@Composable
fun ChatScreen(
    viewModel: ChatViewModel = viewModel()
) {
    val uiState by viewModel.uiState.collectAsState()
    val isSpeaking by viewModel.isSpeaking.collectAsState()
    val listState = rememberLazyListState()
    val context = LocalContext.current
    var micPermissionDenied by remember { mutableStateOf(false) }

    val micPermissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted) {
            micPermissionDenied = false
            viewModel.toggleListening()
        } else {
            micPermissionDenied = true
        }
    }

    LaunchedEffect(uiState.messages.size) {
        if (uiState.messages.isNotEmpty()) {
            listState.animateScrollToItem(uiState.messages.lastIndex)
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        LazyColumn(
            state = listState,
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
            contentPadding = PaddingValues(vertical = 16.dp)
        ) {
            items(uiState.messages) { message ->
                MessageBubble(message)
            }
            if (uiState.isSending) {
                item { TypingIndicator() }
            }
        }

        if (uiState.isListening) {
            Text(
                text = "Listening…",
                color = MaterialTheme.colorScheme.primary,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp)
            )
        }

        if (micPermissionDenied) {
            Text(
                text = "Microphone permission is needed for voice input.",
                color = MaterialTheme.colorScheme.error,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp)
            )
        }

        uiState.errorMessage?.let { error ->
            Text(
                text = error,
                color = MaterialTheme.colorScheme.error,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp)
            )
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            OutlinedTextField(
                value = uiState.input,
                onValueChange = viewModel::onInputChanged,
                modifier = Modifier.weight(1f),
                placeholder = { Text("Message NEAR") },
                singleLine = true
            )

            if (isSpeaking) {
                IconButton(onClick = viewModel::stopSpeaking) {
                    Icon(Icons.Default.Stop, contentDescription = "Stop speaking")
                }
            }

            IconButton(
                onClick = {
                    val hasPermission = ContextCompat.checkSelfPermission(
                        context,
                        Manifest.permission.RECORD_AUDIO
                    ) == PackageManager.PERMISSION_GRANTED

                    if (hasPermission) {
                        micPermissionDenied = false
                        viewModel.toggleListening()
                    } else {
                        micPermissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
                    }
                }
            ) {
                Icon(
                    if (uiState.isListening) Icons.Default.MicOff else Icons.Default.Mic,
                    contentDescription = if (uiState.isListening) "Stop listening" else "Start listening"
                )
            }

            IconButton(
                onClick = viewModel::sendMessage,
                enabled = uiState.input.isNotBlank() && !uiState.isSending
            ) {
                Icon(Icons.Default.Send, contentDescription = "Send")
            }
        }
    }
}

@Composable
private fun MessageBubble(message: ChatMessage) {
    val isUser = message.role == ChatMessage.Role.USER
    Column(
        modifier = Modifier.fillMaxWidth(),
        horizontalAlignment = if (isUser) Alignment.End else Alignment.Start
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = if (isUser) Arrangement.End else Arrangement.Start
        ) {
            Surface(
                color = if (isUser) MaterialTheme.colorScheme.primary
                        else MaterialTheme.colorScheme.surfaceVariant,
                shape = MaterialTheme.shapes.medium
            ) {
                Text(
                    text = message.text,
                    modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp),
                    color = if (isUser) MaterialTheme.colorScheme.onPrimary
                            else MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }
        if (!isUser && message.detectedLanguage != null) {
            Text(
                text = "Detected: ${message.detectedLanguage}",
                style = MaterialTheme.typography.labelLarge,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(start = 12.dp, top = 2.dp)
            )
        }
    }
}

@Composable
private fun TypingIndicator() {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Start) {
        Box(modifier = Modifier.padding(8.dp)) {
            CircularProgressIndicator(modifier = Modifier.padding(4.dp))
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# Voice Settings — real screen: auto-speak toggle, rate/pitch sliders,
# voice picker
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/voicesettings/VoiceSettingsViewModel.kt << 'EOF'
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
}
EOF

cat > app/src/main/java/com/near/assistant/ui/voicesettings/VoiceSettingsScreen.kt << 'EOF'
package com.near.assistant.ui.voicesettings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun VoiceSettingsScreen(
    viewModel: VoiceSettingsViewModel = viewModel()
) {
    val settings by viewModel.voiceSettings.collectAsState()
    val availableVoices by viewModel.availableVoices.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Voice Settings", style = MaterialTheme.typography.titleLarge)

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 24.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(text = "Speak NEAR's replies aloud")
            Switch(checked = settings.autoSpeak, onCheckedChange = viewModel::setAutoSpeak)
        }

        Text(
            text = "Speech rate: ${"%.1f".format(settings.speechRate)}x",
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(top = 24.dp)
        )
        Slider(
            value = settings.speechRate,
            onValueChange = viewModel::setSpeechRate,
            valueRange = 0.5f..2.0f
        )

        Text(
            text = "Pitch: ${"%.1f".format(settings.pitch)}",
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(top = 16.dp)
        )
        Slider(
            value = settings.pitch,
            onValueChange = viewModel::setPitch,
            valueRange = 0.5f..2.0f
        )

        Text(
            text = "Voice",
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .selectable(
                    selected = settings.voiceName == null,
                    onClick = { viewModel.setVoiceName(null) }
                )
                .padding(vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            RadioButton(selected = settings.voiceName == null, onClick = { viewModel.setVoiceName(null) })
            Text(text = "Default", modifier = Modifier.padding(start = 8.dp))
        }

        availableVoices.forEach { voice ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .selectable(
                        selected = settings.voiceName == voice.name,
                        onClick = { viewModel.setVoiceName(voice.name) }
                    )
                    .padding(vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                RadioButton(
                    selected = settings.voiceName == voice.name,
                    onClick = { viewModel.setVoiceName(voice.name) }
                )
                Text(text = voice.name, modifier = Modifier.padding(start = 8.dp))
            }
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# README update
# ----------------------------------------------------------------------------
cat > README.md << 'EOF'
# NEAR — Personal Android AI Assistant

A voice-first, multilingual, Gemini-backed personal assistant for Android,
built and compiled entirely through Termux + GitHub Actions (no Android
Studio required).

## Current status

**Milestone 4 — Speech recognition & text-to-speech.** Builds on
Milestones 1–3 with:

- A mic button in Chat (push-to-talk): tap to listen, speak naturally,
  recognition auto-sends your message once you stop talking. Partial
  results show live in the input field while listening.
- NEAR speaks its replies aloud via TextToSpeech, toggleable in **Voice
  Settings**, with speech-rate and pitch sliders and a voice picker.
- A visible "Stop speaking" button appears whenever NEAR is talking.
- Starting a new listen session always stops any ongoing speech first —
  NEAR never picks up its own voice as a new command.
- NEAR's detected reply language (Milestone 3's on-device detector) is
  passed to TextToSpeech so playback locale roughly matches the reply.

**Scope decision, per the brief:** this is foreground, push-to-talk only.
No background listening, no wake word ("Hey NEAR"), no foreground
service — those are explicitly later concerns, and the brief is clear
that faking always-on listening with a permanently running
SpeechRecognizer is not acceptable.

Still not implemented: persistent conversation memory, device control,
automation, security beyond App Check — later milestones.

## Permissions this milestone adds

- `RECORD_AUDIO` — requested at runtime, only when the mic button is
  first tapped (not at install, not preemptively).

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: tap the mic icon, grant the microphone permission when
  asked, speak a message — it should transcribe live and auto-send when
  you stop talking. NEAR's reply should play aloud (toggle this off in
  Voice Settings if you'd rather it stayed silent). Try the Stop-speaking
  button mid-reply, and try adjusting rate/pitch/voice in Voice Settings.
EOF

echo ""
echo "Milestone 4 changes applied."
echo "Next: git add . && git commit -m 'Milestone 4: speech recognition and text-to-speech' && git push"
