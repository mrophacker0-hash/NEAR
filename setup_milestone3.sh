#!/usr/bin/env bash
# ============================================================================
# NEAR — Milestone 3 setup script
#
# Run this INSIDE your existing ~/NEAR repo:
#   cd ~/NEAR
#   bash setup_milestone3.sh
#   git add .
#   git commit -m "Milestone 3: multilingual chat (English/Bangla/Hindi)"
#   git push
#
# What this adds: a language preference (Auto/English/Bangla/Hindi)
# stored in DataStore and editable from AI Settings, folded into the
# system instruction sent with every message; on-device language
# detection (ML Kit) applied to NEAR's own replies, as groundwork for
# picking a TTS voice in Milestone 4; and a fix to a Milestone 2 bug
# where the system instruction was baked into the Gemini model once and
# never actually updated per request.
#
# Honest limitation: ML Kit's on-device detector handles Bengali script,
# Devanagari script, and even Romanized Hindi, but NOT Romanized Bangla
# ("Banglish") — for that, the system instruction asks Gemini itself to
# mirror the user's language/script, which is more reliable here than any
# on-device heuristic.
# ============================================================================
set -euo pipefail

if [ ! -f "settings.gradle.kts" ]; then
  echo "This doesn't look like the NEAR repo root (no settings.gradle.kts found)."
  echo "cd into ~/NEAR first."
  exit 1
fi

echo "Applying Milestone 3 changes..."

mkdir -p app/src/main/java/com/near/assistant/data/preferences

# ----------------------------------------------------------------------------
# Version catalog — add ML Kit language-id, DataStore, coroutines-play-services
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
# App build file — add the three new dependencies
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
        versionCode = 3
        versionName = "0.3.0-milestone3"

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
# Core — language preference enum
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/core/LanguagePreference.kt << 'EOF'
package com.near.assistant.core

/**
 * The user's chosen reply language, editable from AI Settings and
 * persisted via LanguagePreferenceStore. AUTO lets Gemini mirror
 * whatever language/script the user writes in (see
 * PersonalityConfig.systemInstructionFor).
 */
enum class LanguagePreference(val label: String) {
    AUTO("Auto-detect"),
    ENGLISH("English"),
    BANGLA("Bangla (বাংলা)"),
    HINDI("Hindi (हिन्दी)")
}
EOF

# ----------------------------------------------------------------------------
# Core — on-device language detector (ML Kit), best-effort
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/core/LanguageDetector.kt << 'EOF'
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
EOF

# ----------------------------------------------------------------------------
# Core — personality now varies by language preference (fixes the
# Milestone 2 bug where systemInstruction was baked in once and ignored
# thereafter)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/core/PersonalityConfig.kt << 'EOF'
package com.near.assistant.core

/**
 * NEAR's personality and system instruction, centralized here so it can
 * be tuned without touching any AI or UI code. The language directive is
 * appended based on the user's AI Settings preference — AUTO asks Gemini
 * to mirror the user's own language/script (including mixed and
 * Romanized text), the others pin a fixed reply language regardless of
 * what the user writes in.
 */
object PersonalityConfig {

    private val basePersonality: String = """
        You are NEAR, a personal Android assistant. Be intelligent,
        professional, and friendly without being excessively cheerful. Be
        logical and honest — don't agree with the user merely to please
        them, and challenge incorrect assumptions when it matters. You can
        use subtle humor and sarcasm, and you understand sarcasm and jokes
        from the user. Give practical, direct answers and adapt your
        response length to the situation. Ask a relevant follow-up
        question when something is genuinely ambiguous, but don't
        interrogate the user over something you could reasonably infer.
    """.trimIndent()

    fun systemInstructionFor(languagePreference: LanguagePreference): String {
        val languageDirective = when (languagePreference) {
            LanguagePreference.AUTO ->
                "Detect the language the user is writing in — including Bangla " +
                    "(Bengali script or Romanized \"Banglish\") and Hindi " +
                    "(Devanagari or Romanized) — and reply in that same language " +
                    "and script. If a message mixes languages, mirror that mix " +
                    "naturally rather than forcing a single language."
            LanguagePreference.ENGLISH ->
                "Always reply in English, regardless of what language or script " +
                    "the user writes in."
            LanguagePreference.BANGLA ->
                "Always reply in Bangla (Bengali script), regardless of what " +
                    "language or script the user writes in."
            LanguagePreference.HINDI ->
                "Always reply in Hindi (Devanagari script), regardless of what " +
                    "language or script the user writes in."
        }
        return "$basePersonality\n\n$languageDirective"
    }
}
EOF

# ----------------------------------------------------------------------------
# Data layer — DataStore-backed language preference
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/data/preferences/LanguagePreferenceStore.kt << 'EOF'
package com.near.assistant.data.preferences

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.near.assistant.core.LanguagePreference
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.dataStore by preferencesDataStore(name = "near_settings")

/**
 * Persists the user's chosen reply language across app restarts. This is
 * a settings preference, not conversation memory — Milestone 5 adds the
 * latter separately.
 */
class LanguagePreferenceStore(private val context: Context) {
    private val key = stringPreferencesKey("language_preference")

    val languagePreference: Flow<LanguagePreference> = context.dataStore.data.map { prefs ->
        LanguagePreference.entries.firstOrNull { it.name == prefs[key] } ?: LanguagePreference.AUTO
    }

    suspend fun setLanguagePreference(preference: LanguagePreference) {
        context.dataStore.edit { it[key] = preference.name }
    }
}
EOF

# ----------------------------------------------------------------------------
# AI layer — fix: build the model fresh per call using the actual
# systemInstruction parameter, instead of baking one in via `by lazy`
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ai/GeminiAiService.kt << 'EOF'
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
EOF

# ----------------------------------------------------------------------------
# AI layer — ChatMessage gets an optional detected-language tag
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ai/AiService.kt << 'EOF'
package com.near.assistant.ai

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
}
EOF

# ----------------------------------------------------------------------------
# Chat ViewModel — now an AndroidViewModel so it can read the language
# preference from DataStore, and folds language into the system
# instruction every send
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/chat/ChatViewModel.kt << 'EOF'
package com.near.assistant.ui.chat

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.ai.AiResult
import com.near.assistant.ai.ChatMessage
import com.near.assistant.ai.GeminiAiService
import com.near.assistant.core.LanguageDetector
import com.near.assistant.core.LanguagePreference
import com.near.assistant.core.PersonalityConfig
import com.near.assistant.data.preferences.LanguagePreferenceStore
import com.near.assistant.domain.usecase.SendMessageUseCase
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
    val errorMessage: String? = null
)

/**
 * Milestone 3: the AI Settings language preference is folded into the
 * system instruction sent with every message, and NEAR's own reply is
 * run through on-device language detection. Conversation itself is still
 * in-memory only — Milestone 5 adds persistence.
 */
class ChatViewModel @JvmOverloads constructor(
    application: Application,
    private val sendMessageUseCase: SendMessageUseCase = SendMessageUseCase(GeminiAiService())
) : AndroidViewModel(application) {

    private val languagePreferenceStore = LanguagePreferenceStore(application)
    private val languagePreference: StateFlow<LanguagePreference> = languagePreferenceStore.languagePreference
        .stateIn(viewModelScope, SharingStarted.Eagerly, LanguagePreference.AUTO)

    private val _uiState = MutableStateFlow(ChatUiState())
    val uiState: StateFlow<ChatUiState> = _uiState.asStateFlow()

    fun onInputChanged(newValue: String) {
        _uiState.update { it.copy(input = newValue, errorMessage = null) }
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
                }
                is AiResult.Failure -> {
                    _uiState.update { it.copy(isSending = false, errorMessage = result.message) }
                }
            }
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# Chat screen — show the detected language under NEAR's own replies
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/chat/ChatScreen.kt << 'EOF'
package com.near.assistant.ui.chat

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
import androidx.compose.material.icons.filled.Send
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
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.near.assistant.ai.ChatMessage

@Composable
fun ChatScreen(
    viewModel: ChatViewModel = viewModel()
) {
    val uiState by viewModel.uiState.collectAsState()
    val listState = rememberLazyListState()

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
# AI Settings — real screen: language preference picker
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/aisettings/AiSettingsViewModel.kt << 'EOF'
package com.near.assistant.ui.aisettings

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.core.LanguagePreference
import com.near.assistant.data.preferences.LanguagePreferenceStore
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

class AiSettingsViewModel(application: Application) : AndroidViewModel(application) {
    private val store = LanguagePreferenceStore(application)

    val languagePreference: StateFlow<LanguagePreference> = store.languagePreference
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), LanguagePreference.AUTO)

    fun setLanguagePreference(preference: LanguagePreference) {
        viewModelScope.launch { store.setLanguagePreference(preference) }
    }
}
EOF

cat > app/src/main/java/com/near/assistant/ui/aisettings/AiSettingsScreen.kt << 'EOF'
package com.near.assistant.ui.aisettings

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.near.assistant.core.LanguagePreference

@Composable
fun AiSettingsScreen(
    viewModel: AiSettingsViewModel = viewModel()
) {
    val currentPreference by viewModel.languagePreference.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "AI Settings", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Reply language",
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )
        LanguagePreference.entries.forEach { preference ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .selectable(
                        selected = currentPreference == preference,
                        onClick = { viewModel.setLanguagePreference(preference) }
                    )
                    .padding(vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                RadioButton(
                    selected = currentPreference == preference,
                    onClick = { viewModel.setLanguagePreference(preference) }
                )
                Text(text = preference.label, modifier = Modifier.padding(start = 8.dp))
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

**Milestone 3 — Multilingual chat.** Builds on Milestones 1–2 with:

- A language preference (Auto-detect / English / Bangla / Hindi), set
  from **AI Settings**, persisted across restarts via DataStore.
- The preference is folded into NEAR's system instruction on every
  message: AUTO asks Gemini to mirror whatever language/script the user
  writes in (including Romanized Bangla/Hindi and mixed-language
  messages); the others pin a fixed reply language.
- On-device language detection (ML Kit, bundled model) applied to NEAR's
  own replies, shown under each reply in Chat — groundwork for picking a
  matching TTS voice in Milestone 4.
- **Bug fix from Milestone 2:** the Gemini model was being built once
  with a fixed system instruction and reused — harmless while the
  instruction never changed, but it would have silently ignored language
  switching. The model is now built fresh per request using the actual
  instruction passed in.

**Known limitation:** ML Kit's on-device detector does not support
Romanized Bangla ("Banglish") detection — only native-script Bengali,
Devanagari, and Romanized Hindi. Multilingual support doesn't depend on
the detector catching this case; Gemini's own language-mirroring handles
it instead.

Still not implemented: voice I/O, persistent conversation memory, device
control, automation, security beyond App Check — all later milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: set a language in AI Settings, go to Chat, send a message —
  NEAR should reply in that language regardless of what you typed. Set it
  to Auto-detect and try writing in Bengali script, Devanagari, English,
  or Romanized Hindi — NEAR should mirror it. Each of NEAR's replies
  shows a "Detected: <code>" line underneath from the on-device detector.
EOF

echo ""
echo "Milestone 3 changes applied."
echo "Next: git add . && git commit -m 'Milestone 3: multilingual chat (English/Bangla/Hindi)' && git push"
