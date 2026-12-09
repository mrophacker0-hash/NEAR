#!/usr/bin/env bash
# ============================================================================
# NEAR — Milestone 9 setup script
#
# Run this INSIDE your existing ~/NEAR repo:
#   cd ~/NEAR
#   bash setup_milestone9.sh
#   git add .
#   git commit -m "Milestone 9: security and authentication (BiometricPrompt)"
#   git push
#
# What this adds:
#   - Real BiometricPrompt integration (androidx.biometric, stable 1.1.0)
#     gating the two genuinely sensitive actions NEAR has so far:
#     confirming a call, and clearing conversation history / long-term
#     memory. This sits on TOP of the existing in-app confirmation
#     dialogs, not instead of them — tapping "Call" or "Clear" now
#     triggers the system biometric/device-credential prompt before the
#     action actually runs.
#   - Falls back to PIN/pattern/password if no biometric is enrolled
#     (BIOMETRIC_WEAK | DEVICE_CREDENTIAL on API 30+, BIOMETRIC_WEAK
#     alone below that, per Android's own documented compatibility
#     notes), and skips the prompt entirely (rather than locking the
#     user out) if the device has no secure lock screen set up at all.
#   - A 5-minute "session" window: once authenticated, further sensitive
#     actions within that window don't re-prompt — avoids a biometric
#     popup for every single step of a multi-action conversation.
#   - A new "Require biometric confirmation for sensitive actions"
#     toggle in Security & Privacy (on by default).
#
# Deliberately NOT implemented: voice-based owner verification. The
# brief explicitly flags that voice verification must never be treated
# as real authentication on its own, and building a half-working
# speaker-verification model (proper enrollment + embeddings) is a much
# bigger, separate undertaking — shipping something weak and calling it
# security would be worse than not having it. BiometricPrompt (real
# fingerprint/face/PIN via Android's own secure APIs) is the actual
# authentication mechanism here.
#
# Also deliberately NOT added: EncryptedSharedPreferences or similar.
# NEAR doesn't store passwords, tokens, or other secrets in its own
# preferences — Android's standard per-app sandboxing already protects
# what IS stored (language/voice/memory toggles, local conversation
# history). If a future milestone stores something genuinely sensitive,
# that's the point to add encryption at rest, not before.
# ============================================================================
set -euo pipefail

if [ ! -f "settings.gradle.kts" ]; then
  echo "This doesn't look like the NEAR repo root (no settings.gradle.kts found)."
  echo "cd into ~/NEAR first."
  exit 1
fi

echo "Applying Milestone 9 changes..."

mkdir -p app/src/main/java/com/near/assistant/ui/components

# ----------------------------------------------------------------------------
# Version catalog — add androidx.biometric (stable 1.1.0)
# ----------------------------------------------------------------------------
cat > gradle/libs.versions.toml << 'EOF'
[versions]
agp = "8.6.1"
kotlin = "2.0.21"
ksp = "2.0.21-1.0.28"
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
room = "2.8.5"
kotlinxSerializationJson = "1.7.3"
biometric = "1.1.0"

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
androidx-room-runtime = { group = "androidx.room", name = "room-runtime", version.ref = "room" }
androidx-room-ktx = { group = "androidx.room", name = "room-ktx", version.ref = "room" }
androidx-room-compiler = { group = "androidx.room", name = "room-compiler", version.ref = "room" }
kotlinx-serialization-json = { group = "org.jetbrains.kotlinx", name = "kotlinx-serialization-json", version.ref = "kotlinxSerializationJson" }
androidx-biometric = { group = "androidx.biometric", name = "biometric", version.ref = "biometric" }

[plugins]
android-application = { id = "com.android.application", version.ref = "agp" }
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
kotlin-compose = { id = "org.jetbrains.kotlin.plugin.compose", version.ref = "kotlin" }
google-services = { id = "com.google.gms.google-services", version.ref = "googleServicesPlugin" }
ksp = { id = "com.google.devtools.ksp", version.ref = "ksp" }
EOF

# ----------------------------------------------------------------------------
# App build file — add biometric, bump version
# ----------------------------------------------------------------------------
cat > app/build.gradle.kts << 'EOF'
plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.google.services)
    alias(libs.plugins.ksp)
}

android {
    namespace = "com.near.assistant"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.near.assistant"
        minSdk = 26
        targetSdk = 35
        versionCode = 9
        versionName = "0.9.0-milestone9"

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

    implementation(libs.androidx.room.runtime)
    implementation(libs.androidx.room.ktx)
    ksp(libs.androidx.room.compiler)

    implementation(libs.kotlinx.serialization.json)

    implementation(libs.androidx.biometric)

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
# MainActivity — BiometricPrompt needs a FragmentActivity, not a plain
# ComponentActivity. FragmentActivity IS a ComponentActivity (it extends
# it), so this is a safe, backward-compatible change — nothing about
# setContent{} or existing behavior changes.
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/MainActivity.kt << 'EOF'
package com.near.assistant

import android.os.Bundle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.fragment.app.FragmentActivity
import com.near.assistant.ui.navigation.NearApp
import com.near.assistant.ui.theme.NearTheme

class MainActivity : FragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent {
            NearTheme {
                NearApp()
            }
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# Security — BiometricPrompt wrapper + session window
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/security/BiometricAuthManager.kt << 'EOF'
package com.near.assistant.security

import android.os.Build
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity

/**
 * Wraps Android's own BiometricPrompt — real fingerprint/face/PIN
 * authentication via the OS, never a bypass of the lock screen. Falls
 * back to PIN/pattern/password if no biometric is enrolled (combining
 * BIOMETRIC_WEAK with DEVICE_CREDENTIAL is only reliable from API 30 per
 * Android's own compatibility notes, so older OS versions fall back to
 * BIOMETRIC_WEAK alone). If the device has no secure lock screen set up
 * at all, authentication is skipped rather than permanently blocking the
 * user out of a feature they have no way to unlock.
 */
object BiometricAuthManager {

    private fun allowedAuthenticators(): Int = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
        BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL
    } else {
        BiometricManager.Authenticators.BIOMETRIC_WEAK
    }

    fun isAvailable(activity: FragmentActivity): Boolean {
        val manager = BiometricManager.from(activity)
        return manager.canAuthenticate(allowedAuthenticators()) == BiometricManager.BIOMETRIC_SUCCESS
    }

    fun authenticate(
        activity: FragmentActivity,
        title: String,
        subtitle: String,
        onSuccess: () -> Unit,
        onFailure: (String) -> Unit
    ) {
        if (!isAvailable(activity)) {
            // No usable biometric or device credential enrolled — proceed
            // without blocking the user, rather than locking them out of
            // a feature because they haven't set up a screen lock.
            onSuccess()
            return
        }

        val executor = ContextCompat.getMainExecutor(activity)
        val callback = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                onSuccess()
            }

            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                onFailure(errString.toString())
            }

            override fun onAuthenticationFailed() {
                // A single failed attempt (e.g. wrong fingerprint read) —
                // the prompt stays open for another try, not final.
            }
        }

        val prompt = BiometricPrompt(activity, executor, callback)
        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setSubtitle(subtitle)
            .setAllowedAuthenticators(allowedAuthenticators())
            .build()

        prompt.authenticate(promptInfo)
    }
}
EOF

cat > app/src/main/java/com/near/assistant/security/AuthSession.kt << 'EOF'
package com.near.assistant.security

/**
 * A lightweight, in-memory "session": once the user authenticates for
 * one sensitive action, further sensitive actions within the window
 * don't re-prompt. Resets naturally on process death — nothing here is
 * persisted, by design, since a session shouldn't outlive the app
 * process.
 */
object AuthSession {
    private const val SESSION_WINDOW_MS = 5 * 60 * 1000L
    private var lastAuthenticatedAt: Long = 0L

    fun markAuthenticated() {
        lastAuthenticatedAt = System.currentTimeMillis()
    }

    fun isRecentlyAuthenticated(): Boolean =
        System.currentTimeMillis() - lastAuthenticatedAt < SESSION_WINDOW_MS
}
EOF

# ----------------------------------------------------------------------------
# Data layer — security preference toggle (DataStore, same pattern as
# every other reactive UI-bound setting in this app)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/preferences/SecurityPreferencesStore.kt << 'EOF'
package com.near.assistant.data.preferences

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.securityDataStore by preferencesDataStore(name = "near_security_settings")

data class SecurityPreferences(
    val requireBiometricForSensitiveActions: Boolean = true
)

class SecurityPreferencesStore(private val context: Context) {
    private val key = booleanPreferencesKey("require_biometric")

    val preferences: Flow<SecurityPreferences> = context.securityDataStore.data.map { prefs ->
        SecurityPreferences(requireBiometricForSensitiveActions = prefs[key] ?: true)
    }

    suspend fun setRequireBiometric(enabled: Boolean) {
        context.securityDataStore.edit { it[key] = enabled }
    }
}
EOF

# ----------------------------------------------------------------------------
# Reusable Compose helper: triggers the biometric prompt using whatever
# Activity currently hosts the Composable
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/components/BiometricAuthLauncher.kt << 'EOF'
package com.near.assistant.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext
import androidx.fragment.app.FragmentActivity
import com.near.assistant.security.BiometricAuthManager

/**
 * Returns a function that triggers Android's BiometricPrompt, anchored
 * to whatever Activity currently hosts this Composable. Used by every
 * screen that gates a sensitive action behind authentication, so the
 * BiometricPrompt setup isn't duplicated per screen.
 */
@Composable
fun rememberBiometricAuthLauncher(): (
    title: String,
    subtitle: String,
    onSuccess: () -> Unit,
    onFailure: (String) -> Unit
) -> Unit {
    val context = LocalContext.current
    return { title, subtitle, onSuccess, onFailure ->
        val activity = context as? FragmentActivity
        if (activity == null) {
            onFailure("Biometric prompt isn't available here.")
        } else {
            BiometricAuthManager.authenticate(activity, title, subtitle, onSuccess, onFailure)
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# Chat ViewModel — expose securityPreferences (no change to the actual
# confirm/cancel logic; the Composable layer decides whether to go
# through biometric first)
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
import com.near.assistant.core.VoiceSettings
import com.near.assistant.data.local.AppDatabase
import com.near.assistant.data.preferences.LanguagePreferenceStore
import com.near.assistant.data.preferences.MemoryPreferencesStore
import com.near.assistant.data.preferences.SecurityPreferences
import com.near.assistant.data.preferences.SecurityPreferencesStore
import com.near.assistant.data.preferences.VoiceSettingsStore
import com.near.assistant.data.repository.ConversationRepository
import com.near.assistant.device.AndroidActionExecutor
import com.near.assistant.device.CallLauncher
import com.near.assistant.domain.model.PendingConfirmation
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
    val errorMessage: String? = null,
    val pendingConfirmation: PendingConfirmation? = null
)

/**
 * Milestone 9: exposes securityPreferences so ChatScreen can decide
 * whether confirming a call should go through BiometricPrompt first.
 * confirmPendingCall()/cancelPendingCall() themselves are unchanged —
 * the biometric gate is a Composable-layer concern, not baked into the
 * ViewModel, since BiometricPrompt needs an Activity reference the
 * ViewModel doesn't (and shouldn't) hold.
 */
class ChatViewModel @JvmOverloads constructor(
    application: Application,
    private val sendMessageUseCase: SendMessageUseCase =
        SendMessageUseCase(GeminiAiService(AndroidActionExecutor(application)))
) : AndroidViewModel(application) {

    private val languagePreferenceStore = LanguagePreferenceStore(application)
    private val languagePreference: StateFlow<LanguagePreference> = languagePreferenceStore.languagePreference
        .stateIn(viewModelScope, SharingStarted.Eagerly, LanguagePreference.AUTO)

    private val voiceSettingsStore = VoiceSettingsStore(application)
    private val voiceSettings: StateFlow<VoiceSettings> = voiceSettingsStore.voiceSettings
        .stateIn(viewModelScope, SharingStarted.Eagerly, VoiceSettings())

    private val memoryPreferencesStore = MemoryPreferencesStore(application)
    private val memoryPreferences = memoryPreferencesStore.preferences
        .stateIn(viewModelScope, SharingStarted.Eagerly, com.near.assistant.data.preferences.MemoryPreferences())

    private val securityPreferencesStore = SecurityPreferencesStore(application)
    val securityPreferences: StateFlow<SecurityPreferences> = securityPreferencesStore.preferences
        .stateIn(viewModelScope, SharingStarted.Eagerly, SecurityPreferences())

    private val database = AppDatabase.getInstance(application)
    private val conversationRepository = ConversationRepository(database.conversationDao())

    private val speechInputManager = SpeechInputManager(application)
    private val speechOutputManager = (application as NearApplication).speechOutputManager
    val isSpeaking: StateFlow<Boolean> = speechOutputManager.isSpeaking

    private val callLauncher = CallLauncher(application)

    private var listenJob: Job? = null

    private val _uiState = MutableStateFlow(ChatUiState())
    val uiState: StateFlow<ChatUiState> = _uiState.asStateFlow()

    init {
        viewModelScope.launch {
            val history = conversationRepository.allOnce()
            if (history.isNotEmpty()) {
                _uiState.update { it.copy(messages = history) }
            }
        }
    }

    fun onInputChanged(newValue: String) {
        _uiState.update { it.copy(input = newValue, errorMessage = null) }
    }

    fun startNewConversation() {
        stopListening()
        speechOutputManager.stop()
        _uiState.update {
            it.copy(
                messages = emptyList(),
                input = "",
                isSending = false,
                errorMessage = null,
                pendingConfirmation = null
            )
        }
        viewModelScope.launch { conversationRepository.clear() }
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

    fun confirmPendingCall() {
        val pending = _uiState.value.pendingConfirmation ?: return
        callLauncher.dial(pending.phoneNumber)
        _uiState.update { it.copy(pendingConfirmation = null) }
    }

    fun cancelPendingCall() {
        _uiState.update { it.copy(pendingConfirmation = null) }
        val cancelMessage = ChatMessage(role = ChatMessage.Role.MODEL, text = "Okay, not calling.")
        _uiState.update { it.copy(messages = it.messages + cancelMessage) }
        viewModelScope.launch {
            if (memoryPreferences.value.persistConversation) {
                conversationRepository.append(cancelMessage)
            }
        }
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
            if (memoryPreferences.value.persistConversation) {
                conversationRepository.append(userMessage)
            }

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

                    if (memoryPreferences.value.persistConversation) {
                        conversationRepository.append(reply)
                    }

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
                is AiResult.ConfirmationRequired -> {
                    val prompt = "Found ${result.pending.contactName} (${result.pending.phoneNumber}). " +
                        "Want me to open the dialer to call them?"
                    val promptMessage = ChatMessage(role = ChatMessage.Role.MODEL, text = prompt)
                    _uiState.update {
                        it.copy(
                            messages = it.messages + promptMessage,
                            isSending = false,
                            pendingConfirmation = result.pending
                        )
                    }
                    if (memoryPreferences.value.persistConversation) {
                        conversationRepository.append(promptMessage)
                    }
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
# Chat screen — confirming a call now goes through BiometricPrompt first
# when required and not recently authenticated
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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AddComment
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MicOff
import androidx.compose.material.icons.filled.Send
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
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
import com.near.assistant.security.AuthSession
import com.near.assistant.ui.components.rememberBiometricAuthLauncher

@Composable
fun ChatScreen(
    viewModel: ChatViewModel = viewModel()
) {
    val uiState by viewModel.uiState.collectAsState()
    val isSpeaking by viewModel.isSpeaking.collectAsState()
    val securityPreferences by viewModel.securityPreferences.collectAsState()
    val listState = rememberLazyListState()
    val context = LocalContext.current
    val biometricAuth = rememberBiometricAuthLauncher()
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
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 4.dp),
            horizontalArrangement = Arrangement.End
        ) {
            IconButton(onClick = viewModel::startNewConversation) {
                Icon(Icons.Default.AddComment, contentDescription = "New conversation")
            }
        }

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

    uiState.pendingConfirmation?.let { pending ->
        AlertDialog(
            onDismissRequest = viewModel::cancelPendingCall,
            title = { Text("Confirm call") },
            text = { Text("Call ${pending.contactName} at ${pending.phoneNumber}?") },
            confirmButton = {
                TextButton(
                    onClick = {
                        if (securityPreferences.requireBiometricForSensitiveActions &&
                            !AuthSession.isRecentlyAuthenticated()
                        ) {
                            biometricAuth(
                                "Confirm call",
                                "Authenticate to call ${pending.contactName}",
                                {
                                    AuthSession.markAuthenticated()
                                    viewModel.confirmPendingCall()
                                },
                                { viewModel.cancelPendingCall() }
                            )
                        } else {
                            viewModel.confirmPendingCall()
                        }
                    }
                ) { Text("Call") }
            },
            dismissButton = {
                TextButton(onClick = viewModel::cancelPendingCall) { Text("Cancel") }
            }
        )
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
# Memory ViewModel — expose securityPreferences (same pattern as Chat)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/memoryscreen/MemoryViewModel.kt << 'EOF'
package com.near.assistant.ui.memoryscreen

import android.app.Application
import android.net.Uri
import androidx.core.content.FileProvider
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.ai.ChatMessage
import com.near.assistant.data.local.AppDatabase
import com.near.assistant.data.preferences.MemoryPreferences
import com.near.assistant.data.preferences.MemoryPreferencesStore
import com.near.assistant.data.preferences.SecurityPreferences
import com.near.assistant.data.preferences.SecurityPreferencesStore
import com.near.assistant.data.repository.ConversationRepository
import com.near.assistant.data.repository.MemoryFact
import com.near.assistant.data.repository.MemoryRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

class MemoryViewModel(application: Application) : AndroidViewModel(application) {
    private val database = AppDatabase.getInstance(application)
    private val memoryRepository = MemoryRepository(database.memoryFactDao())
    private val conversationRepository = ConversationRepository(database.conversationDao())
    private val memoryPreferencesStore = MemoryPreferencesStore(application)
    private val securityPreferencesStore = SecurityPreferencesStore(application)

    val facts: StateFlow<List<MemoryFact>> = memoryRepository.facts
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    val memoryPreferences: StateFlow<MemoryPreferences> = memoryPreferencesStore.preferences
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), MemoryPreferences())

    val securityPreferences: StateFlow<SecurityPreferences> = securityPreferencesStore.preferences
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SecurityPreferences())

    private val _statusMessage = MutableStateFlow<String?>(null)
    val statusMessage: StateFlow<String?> = _statusMessage.asStateFlow()

    private val _exportedFileUri = MutableStateFlow<Uri?>(null)
    val exportedFileUri: StateFlow<Uri?> = _exportedFileUri.asStateFlow()

    fun addFact(content: String) {
        if (content.isBlank()) return
        viewModelScope.launch { memoryRepository.add(content.trim()) }
    }

    fun deleteFact(id: Long) {
        viewModelScope.launch { memoryRepository.delete(id) }
    }

    fun clearAllFacts() {
        viewModelScope.launch {
            memoryRepository.clearAll()
            _statusMessage.value = "All long-term memory cleared."
        }
    }

    fun clearConversationHistory() {
        viewModelScope.launch {
            conversationRepository.clear()
            _statusMessage.value = "Conversation history cleared. Reopen Chat to see it reset."
        }
    }

    fun exportData() {
        viewModelScope.launch {
            try {
                val facts = memoryRepository.allOnce()
                val messages = conversationRepository.allEntitiesOnce()

                val json = JSONObject().apply {
                    put("exportedAt", System.currentTimeMillis())
                    put("memoryFacts", JSONArray().apply {
                        facts.forEach { fact ->
                            put(
                                JSONObject().apply {
                                    put("content", fact.content)
                                    put("createdAt", fact.createdAt)
                                }
                            )
                        }
                    })
                    put("conversation", JSONArray().apply {
                        messages.forEach { message ->
                            put(
                                JSONObject().apply {
                                    put("role", message.role)
                                    put("text", message.text)
                                    put("detectedLanguage", message.detectedLanguage)
                                    put("timestamp", message.timestamp)
                                }
                            )
                        }
                    })
                }

                val context = getApplication<Application>()
                val exportDir = File(context.cacheDir, "exports").apply { mkdirs() }
                val file = File(exportDir, "near_export_${System.currentTimeMillis()}.json")
                file.writeText(json.toString(2))

                val uri = FileProvider.getUriForFile(
                    context,
                    "${context.packageName}.fileprovider",
                    file
                )
                _exportedFileUri.value = uri
            } catch (e: Exception) {
                _statusMessage.value = "Export failed: ${e.message}"
            }
        }
    }

    fun onExportShared() {
        _exportedFileUri.value = null
    }

    fun importData(uri: Uri) {
        viewModelScope.launch {
            try {
                val context = getApplication<Application>()
                val text = context.contentResolver.openInputStream(uri)?.use {
                    it.readBytes().decodeToString()
                } ?: run {
                    _statusMessage.value = "Couldn't read that file."
                    return@launch
                }

                val json = JSONObject(text)
                var importedFacts = 0
                var importedMessages = 0

                json.optJSONArray("memoryFacts")?.let { array ->
                    for (i in 0 until array.length()) {
                        val obj = array.getJSONObject(i)
                        memoryRepository.add(obj.getString("content"))
                        importedFacts++
                    }
                }

                json.optJSONArray("conversation")?.let { array ->
                    for (i in 0 until array.length()) {
                        val obj = array.getJSONObject(i)
                        val role = ChatMessage.Role.valueOf(obj.getString("role"))
                        val messageText = obj.getString("text")
                        val detectedLanguage = if (obj.isNull("detectedLanguage")) {
                            null
                        } else {
                            obj.optString("detectedLanguage")
                        }
                        conversationRepository.append(
                            ChatMessage(role = role, text = messageText, detectedLanguage = detectedLanguage)
                        )
                        importedMessages++
                    }
                }

                _statusMessage.value = "Imported $importedFacts fact(s) and $importedMessages message(s)."
            } catch (e: Exception) {
                _statusMessage.value = "Import failed: ${e.message}"
            }
        }
    }

    fun clearStatusMessage() {
        _statusMessage.value = null
    }
}
EOF

# ----------------------------------------------------------------------------
# Memory screen — clearing facts/history now goes through BiometricPrompt
# first when required
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/memoryscreen/MemoryScreen.kt << 'EOF'
package com.near.assistant.ui.memoryscreen

import android.content.Intent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.near.assistant.security.AuthSession
import com.near.assistant.ui.components.rememberBiometricAuthLauncher
import kotlinx.coroutines.delay

@Composable
fun MemoryScreen(
    viewModel: MemoryViewModel = viewModel()
) {
    val facts by viewModel.facts.collectAsState()
    val memoryPreferences by viewModel.memoryPreferences.collectAsState()
    val securityPreferences by viewModel.securityPreferences.collectAsState()
    val statusMessage by viewModel.statusMessage.collectAsState()
    val exportedFileUri by viewModel.exportedFileUri.collectAsState()
    val context = LocalContext.current
    val biometricAuth = rememberBiometricAuthLauncher()

    var newFactText by remember { mutableStateOf("") }
    var showClearFactsConfirm by remember { mutableStateOf(false) }
    var showClearConversationConfirm by remember { mutableStateOf(false) }

    fun runSecurely(action: () -> Unit) {
        if (securityPreferences.requireBiometricForSensitiveActions && !AuthSession.isRecentlyAuthenticated()) {
            biometricAuth(
                "Confirm",
                "Authenticate to continue",
                {
                    AuthSession.markAuthenticated()
                    action()
                },
                { /* authentication failed or cancelled — do nothing further */ }
            )
        } else {
            action()
        }
    }

    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        uri?.let { viewModel.importData(it) }
    }

    LaunchedEffect(exportedFileUri) {
        exportedFileUri?.let { uri ->
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "application/json"
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(Intent.createChooser(intent, "Export NEAR data"))
            viewModel.onExportShared()
        }
    }

    LaunchedEffect(statusMessage) {
        if (statusMessage != null) {
            delay(4000)
            viewModel.clearStatusMessage()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Memory", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Everything here lives only in this app's local database on your " +
                "device — nothing is uploaded or synced anywhere. NEAR never " +
                "automatically stores passwords, tokens, or other secrets; the facts " +
                "below are only ever added when you type them in yourself.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp)
        )

        statusMessage?.let { message ->
            Text(
                text = message,
                color = MaterialTheme.colorScheme.primary,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(bottom = 8.dp)
            )
        }

        Text(text = "Long-term memory", style = MaterialTheme.typography.titleMedium)

        if (!memoryPreferences.allowLongTermMemory) {
            Text(
                text = "Long-term memory is turned off (Security & Privacy). You can " +
                    "still remove what's already stored below.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.error,
                modifier = Modifier.padding(vertical = 8.dp)
            )
        } else {
            Row(modifier = Modifier.fillMaxWidth().padding(top = 8.dp)) {
                OutlinedTextField(
                    value = newFactText,
                    onValueChange = { newFactText = it },
                    modifier = Modifier.weight(1f),
                    placeholder = { Text("Add something for NEAR to remember") },
                    singleLine = true
                )
                Button(
                    onClick = {
                        viewModel.addFact(newFactText)
                        newFactText = ""
                    },
                    modifier = Modifier.padding(start = 8.dp)
                ) {
                    Text("Add")
                }
            }
        }

        LazyColumn(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(top = 8.dp)
        ) {
            items(facts) { fact ->
                Row(modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                    Text(text = fact.content, modifier = Modifier.weight(1f))
                    IconButton(onClick = { viewModel.deleteFact(fact.id) }) {
                        Icon(Icons.Default.Delete, contentDescription = "Delete")
                    }
                }
                HorizontalDivider()
            }
        }

        if (facts.isNotEmpty()) {
            TextButton(onClick = { showClearFactsConfirm = true }) {
                Text("Clear all long-term memory")
            }
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))

        Text(text = "Conversation history", style = MaterialTheme.typography.titleMedium)
        TextButton(onClick = { showClearConversationConfirm = true }) {
            Text("Clear conversation history")
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            OutlinedButton(onClick = { viewModel.exportData() }) {
                Text("Export data")
            }
            OutlinedButton(onClick = { importLauncher.launch(arrayOf("application/json", "*/*")) }) {
                Text("Import data")
            }
        }
    }

    if (showClearFactsConfirm) {
        AlertDialog(
            onDismissRequest = { showClearFactsConfirm = false },
            title = { Text("Clear all long-term memory?") },
            text = { Text("This permanently deletes everything NEAR remembers long-term. This can't be undone.") },
            confirmButton = {
                TextButton(onClick = {
                    showClearFactsConfirm = false
                    runSecurely { viewModel.clearAllFacts() }
                }) { Text("Clear") }
            },
            dismissButton = {
                TextButton(onClick = { showClearFactsConfirm = false }) { Text("Cancel") }
            }
        )
    }

    if (showClearConversationConfirm) {
        AlertDialog(
            onDismissRequest = { showClearConversationConfirm = false },
            title = { Text("Clear conversation history?") },
            text = { Text("This permanently deletes NEAR's saved chat history. This can't be undone.") },
            confirmButton = {
                TextButton(onClick = {
                    showClearConversationConfirm = false
                    runSecurely { viewModel.clearConversationHistory() }
                }) { Text("Clear") }
            },
            dismissButton = {
                TextButton(onClick = { showClearConversationConfirm = false }) { Text("Cancel") }
            }
        )
    }
}
EOF

# ----------------------------------------------------------------------------
# Security & Privacy — add the new toggle
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/security/SecurityPrivacyViewModel.kt << 'EOF'
package com.near.assistant.ui.security

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.data.preferences.MemoryPreferences
import com.near.assistant.data.preferences.MemoryPreferencesStore
import com.near.assistant.data.preferences.SecurityPreferences
import com.near.assistant.data.preferences.SecurityPreferencesStore
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

class SecurityPrivacyViewModel(application: Application) : AndroidViewModel(application) {
    private val memoryStore = MemoryPreferencesStore(application)
    private val securityStore = SecurityPreferencesStore(application)

    val memoryPreferences: StateFlow<MemoryPreferences> = memoryStore.preferences
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), MemoryPreferences())

    val securityPreferences: StateFlow<SecurityPreferences> = securityStore.preferences
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SecurityPreferences())

    fun setPersistConversation(enabled: Boolean) {
        viewModelScope.launch { memoryStore.setPersistConversation(enabled) }
    }

    fun setAllowLongTermMemory(enabled: Boolean) {
        viewModelScope.launch { memoryStore.setAllowLongTermMemory(enabled) }
    }

    fun setRequireBiometric(enabled: Boolean) {
        viewModelScope.launch { securityStore.setRequireBiometric(enabled) }
    }
}
EOF

cat > app/src/main/java/com/near/assistant/ui/security/SecurityPrivacyScreen.kt << 'EOF'
package com.near.assistant.ui.security

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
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
fun SecurityPrivacyScreen(
    viewModel: SecurityPrivacyViewModel = viewModel()
) {
    val memoryPreferences by viewModel.memoryPreferences.collectAsState()
    val securityPreferences by viewModel.securityPreferences.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(24.dp)
    ) {
        Text(text = "Security & Privacy", style = MaterialTheme.typography.titleLarge)

        Text(
            text = "What NEAR stores and where",
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )
        Text(
            text = "Conversation history and long-term memory facts are stored only " +
                "in a local database on this device, protected by Android's normal " +
                "per-app sandboxing — nothing is uploaded, synced, or backed up to " +
                "any server by NEAR itself. Your messages are sent to Google's " +
                "Gemini API (via Firebase AI Logic) to generate replies, governed by " +
                "Google's own data handling. NEAR does not automatically scan your " +
                "messages for passwords, tokens, or other secrets and never stores " +
                "them automatically — long-term memory only ever contains what you " +
                "manually type into the Memory screen. Because nothing genuinely " +
                "secret is stored, there's no separate encryption layer on top of " +
                "Android's own app sandbox right now — that's the right place to add " +
                "one if that ever changes.",
            style = MaterialTheme.typography.bodyMedium
        )

        Text(
            text = "Confirming sensitive actions",
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )
        Text(
            text = "Calling someone and clearing stored data both require your " +
                "explicit confirmation first. When the toggle below is on, that " +
                "confirmation includes your phone's biometric or screen-lock prompt " +
                "— real Android authentication, not anything NEAR invents itself. " +
                "Once you've authenticated, further sensitive actions within about 5 " +
                "minutes won't re-prompt. If your device has no biometric or screen " +
                "lock set up at all, NEAR skips this step rather than blocking you " +
                "out of a feature you have no way to unlock.",
            style = MaterialTheme.typography.bodyMedium
        )

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Require biometric confirmation for sensitive actions")
            }
            Switch(
                checked = securityPreferences.requireBiometricForSensitiveActions,
                onCheckedChange = viewModel::setRequireBiometric
            )
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 24.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Save conversation history")
                Text(
                    text = "When off, chats still work this session but aren't saved for next time.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
            Switch(
                checked = memoryPreferences.persistConversation,
                onCheckedChange = viewModel::setPersistConversation
            )
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Allow long-term memory")
                Text(
                    text = "When off, you can't add new facts in Memory, but existing ones stay until you delete them.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
            Switch(
                checked = memoryPreferences.allowLongTermMemory,
                onCheckedChange = viewModel::setAllowLongTermMemory
            )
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

**Milestone 9 — Security and authentication.** Builds on Milestones 1–8
with:

- Real BiometricPrompt integration (`androidx.biometric`, stable 1.1.0),
  gating NEAR's two genuinely sensitive actions — confirming a call, and
  clearing conversation history or long-term memory — on top of the
  existing in-app confirmation dialogs, not instead of them.
- Falls back to PIN/pattern/password if no biometric is enrolled, and
  skips the prompt entirely on devices with no secure lock screen set up
  at all, rather than permanently blocking a feature the user has no way
  to unlock.
- A 5-minute in-memory "session" window — authenticate once, further
  sensitive actions shortly after don't re-prompt.
- A new toggle in **Security & Privacy**: "Require biometric
  confirmation for sensitive actions" (on by default).

**Deliberately not implemented:** voice-based owner verification. The
brief is explicit that voice verification must never be treated as real
authentication on its own, and a half-built speaker-verification system
(proper enrollment, voice embeddings) would be a much larger, separate
project — shipping something weak and calling it security would be worse
than not having it. BiometricPrompt is the actual authentication
mechanism here.

**Also deliberately not added:** `EncryptedSharedPreferences` or similar
encryption-at-rest. NEAR doesn't store passwords, tokens, or other
secrets in its own preferences — standard Android per-app sandboxing
already protects what IS stored. That's the right point to add
encryption, not before.

Still not implemented: background monitoring, internet research
summarization, coding assistant mode, release-build optimization —
later milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device, with "Require biometric confirmation" on (the default): ask
  NEAR to call a contact, tap Call in the confirmation dialog — you
  should see your phone's own biometric/lock-screen prompt before the
  dialer opens. Try it again within 5 minutes and confirm it does NOT
  re-prompt (session window). In Memory, try "Clear conversation
  history" or "Clear all long-term memory" and confirm the same
  biometric step appears after the existing Clear dialog. Turn the
  toggle off in Security & Privacy and confirm both flows skip
  biometric and act immediately after the existing dialogs.
EOF

echo ""
echo "Milestone 9 changes applied."
echo "Next: git add . && git commit -m 'Milestone 9: security and authentication (BiometricPrompt)' && git push"
