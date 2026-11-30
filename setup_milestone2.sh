#!/usr/bin/env bash
# ============================================================================
# NEAR — Milestone 2 setup script
#
# Run this INSIDE your existing ~/NEAR repo (the one Milestone 1 created),
# AFTER you've:
#   1. Created a Firebase project and added an Android app with package
#      name com.near.assistant, enabling the Gemini Developer API via
#      Build > AI Logic's guided setup.
#   2. Base64-encoded your downloaded google-services.json and saved it as
#      the GOOGLE_SERVICES_JSON_BASE64 secret in your GitHub repo settings.
#
#   cd ~/NEAR
#   bash setup_milestone2.sh
#   git add .
#   git commit -m "Milestone 2: Gemini integration and personality"
#   git push
#
# What this adds: Firebase + Firebase AI Logic + App Check wiring, an
# AiService abstraction with a GeminiAiService implementation, a central
# PersonalityConfig, a working ChatViewModel/ChatScreen backed by Gemini,
# and a debug-only helper to retrieve the App Check debug token without
# needing Android Studio's Logcat pane. Everything else (memory, voice,
# device control, automation, multilingual) is still later milestones.
#
# NOTE on exact Firebase AI Logic API calls: this SDK is new and still
# evolving. The calls here (Firebase.ai(...), generativeModel(...),
# startChat()/sendMessage(), Firebase.appCheck...) match the current
# official quickstart as of this writing — if a future SDK release
# renames something, check https://firebase.google.com/docs/ai-logic
# first.
# ============================================================================
set -euo pipefail

if [ ! -f "settings.gradle.kts" ]; then
  echo "This doesn't look like the NEAR repo root (no settings.gradle.kts found)."
  echo "cd into ~/NEAR first."
  exit 1
fi

echo "Applying Milestone 2 changes..."

mkdir -p app/src/main/java/com/near/assistant/domain/usecase
mkdir -p app/src/main/java/com/near/assistant/security

# ----------------------------------------------------------------------------
# Version catalog — add Firebase + App Check + google-services plugin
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

[plugins]
android-application = { id = "com.android.application", version.ref = "agp" }
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
kotlin-compose = { id = "org.jetbrains.kotlin.plugin.compose", version.ref = "kotlin" }
google-services = { id = "com.google.gms.google-services", version.ref = "googleServicesPlugin" }
EOF

# ----------------------------------------------------------------------------
# Root build file — register the google-services plugin (not applied here)
# ----------------------------------------------------------------------------
cat > build.gradle.kts << 'EOF'
plugins {
    alias(libs.plugins.android.application) apply false
    alias(libs.plugins.kotlin.android) apply false
    alias(libs.plugins.kotlin.compose) apply false
    alias(libs.plugins.google.services) apply false
}
EOF

# ----------------------------------------------------------------------------
# App build file — apply google-services, add Firebase/App Check deps,
# turn on BuildConfig (needed for BuildConfig.DEBUG in NearApplication)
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
        versionCode = 2
        versionName = "0.2.0-milestone2"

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
# Manifest — add INTERNET / network-state permissions
# ----------------------------------------------------------------------------
cat > app/src/main/AndroidManifest.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />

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
# Application class — Firebase init + App Check
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/NearApplication.kt << 'EOF'
package com.near.assistant

import android.app.Application
import com.google.firebase.Firebase
import com.google.firebase.appcheck.appCheck
import com.google.firebase.appcheck.debug.DebugAppCheckProviderFactory
import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory
import com.google.firebase.initialize

/**
 * Application entry point. Milestone 2 adds Firebase initialization and
 * App Check: debug builds use the debug provider (requires registering a
 * debug token in the Firebase console once — see the About screen in
 * debug builds for how to retrieve it), release builds use Play
 * Integrity, which requires the app to be signed and distributed through
 * a channel Play Integrity recognizes before it will pass.
 */
class NearApplication : Application() {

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
    }
}
EOF

# ----------------------------------------------------------------------------
# Debug-only App Check token reader (phone-only workaround — no Android
# Studio Logcat pane available in this workflow)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/security/DebugAppCheckTokenReader.kt << 'EOF'
package com.near.assistant.security

import android.util.Log
import java.io.BufferedReader
import java.io.InputStreamReader

/**
 * Debug-only helper: reads this app's own recent logcat output to surface
 * the Firebase App Check debug secret that DebugAppCheckProviderFactory
 * logs on first use. Android normally expects you to read this from
 * Android Studio's Logcat pane; since this project is built without
 * Android Studio, we read our own process's log lines instead — apps are
 * generally permitted to read logcat entries tagged under their own UID
 * without any special permission.
 *
 * If this comes back null on your device (some OEM Android builds
 * restrict even own-process logcat reads), the fallback is enabling
 * Developer Options > Wireless debugging, pairing `adb` from any
 * computer, and running `adb logcat -s DebugAppCheckProvider:D` there.
 */
object DebugAppCheckTokenReader {

    fun readDebugSecretFromLogcat(): String? {
        return try {
            val process = Runtime.getRuntime()
                .exec(arrayOf("logcat", "-d", "-s", "DebugAppCheckProvider:D"))
            val output = BufferedReader(InputStreamReader(process.inputStream)).readText()
            val marker = "Enter this debug secret into the allow list"
            output.lineSequence()
                .firstOrNull { it.contains(marker) }
                ?.substringAfterLast(':')
                ?.trim()
        } catch (e: Exception) {
            Log.w("NEAR", "Could not read App Check debug secret from logcat", e)
            null
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# Central personality / system instruction (brief §3)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/core/PersonalityConfig.kt << 'EOF'
package com.near.assistant.core

/**
 * NEAR's personality and system instruction, centralized here so it can
 * be tuned without touching any AI or UI code. A later milestone can move
 * this into DataStore so it's editable from the AI Settings screen
 * without a rebuild; for now it's a single constant.
 */
object PersonalityConfig {
    val systemInstruction: String = """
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
}
EOF

# ----------------------------------------------------------------------------
# AI layer — provider-agnostic interface + Gemini implementation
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

data class ChatMessage(val role: Role, val text: String) {
    enum class Role { USER, MODEL }
}

sealed interface AiResult {
    data class Success(val text: String) : AiResult
    data class Failure(val message: String) : AiResult
}
EOF

cat > app/src/main/java/com/near/assistant/ai/GeminiAiService.kt << 'EOF'
package com.near.assistant.ai

import com.google.firebase.Firebase
import com.google.firebase.ai.ai
import com.google.firebase.ai.type.Content
import com.google.firebase.ai.type.GenerativeBackend
import com.google.firebase.ai.type.content
import com.near.assistant.core.PersonalityConfig
import kotlinx.coroutines.CancellationException

/**
 * Talks to Gemini through Firebase AI Logic (Gemini Developer API
 * backend). This SDK is new and its API surface may shift — verify
 * against https://firebase.google.com/docs/ai-logic if a future release
 * renames something here.
 */
class GeminiAiService : AiService {

    private val model by lazy {
        Firebase.ai(backend = GenerativeBackend.googleAI())
            .generativeModel(
                modelName = MODEL_NAME,
                systemInstruction = content { text(PersonalityConfig.systemInstruction) }
            )
    }

    override suspend fun sendMessage(
        conversation: List<ChatMessage>,
        systemInstruction: String
    ): AiResult {
        if (conversation.isEmpty()) return AiResult.Failure("Nothing to send.")

        return try {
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
        const val MODEL_NAME = "gemini-2.5-flash"
    }
}
EOF

# ----------------------------------------------------------------------------
# Domain layer — thin use case so ViewModels never import ai/ directly
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/domain/usecase/SendMessageUseCase.kt << 'EOF'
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
EOF

# ----------------------------------------------------------------------------
# Chat ViewModel
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/chat/ChatViewModel.kt << 'EOF'
package com.near.assistant.ui.chat

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.ai.AiResult
import com.near.assistant.ai.ChatMessage
import com.near.assistant.ai.GeminiAiService
import com.near.assistant.core.PersonalityConfig
import com.near.assistant.domain.usecase.SendMessageUseCase
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class ChatUiState(
    val messages: List<ChatMessage> = emptyList(),
    val input: String = "",
    val isSending: Boolean = false,
    val errorMessage: String? = null
)

/**
 * Milestone 2 scope: a single conversation held in memory only — no
 * persistence yet (Milestone 5), no multilingual handling yet
 * (Milestone 3), no action routing yet (later milestones).
 */
class ChatViewModel @JvmOverloads constructor(
    private val sendMessageUseCase: SendMessageUseCase = SendMessageUseCase(GeminiAiService())
) : ViewModel() {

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
            when (val result = sendMessageUseCase(conversation, PersonalityConfig.systemInstruction)) {
                is AiResult.Success -> {
                    val reply = ChatMessage(role = ChatMessage.Role.MODEL, text = result.text)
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
# Chat screen — real UI, replacing the Milestone 1 stub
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
# About screen — now also surfaces the App Check debug token (debug only)
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/about/AboutScreen.kt << 'EOF'
package com.near.assistant.ui.about

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.near.assistant.BuildConfig
import com.near.assistant.security.DebugAppCheckTokenReader

@Composable
fun AboutScreen() {
    val context = LocalContext.current
    var debugToken by remember { mutableStateOf<String?>(null) }

    if (BuildConfig.DEBUG) {
        LaunchedEffect(Unit) {
            debugToken = DebugAppCheckTokenReader.readDebugSecretFromLogcat()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(text = "About NEAR", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Milestone 2: Gemini integration & personality.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp)
        )

        if (BuildConfig.DEBUG) {
            Text(
                text = "App Check debug token (debug builds only):",
                style = MaterialTheme.typography.labelLarge,
                modifier = Modifier.padding(top = 24.dp)
            )
            Text(
                text = debugToken
                    ?: "Not found yet — send a chat message first (that's what triggers Firebase to generate and log it), then reopen this screen.",
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(top = 4.dp)
            )
            if (debugToken != null) {
                Button(
                    onClick = { copyDebugTokenToClipboard(context, debugToken!!) },
                    modifier = Modifier.padding(top = 12.dp)
                ) {
                    Text("Copy token")
                }
            }
        }
    }
}

private fun copyDebugTokenToClipboard(context: Context, text: String) {
    val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    clipboard.setPrimaryClip(ClipData.newPlainText("App Check debug token", text))
}
EOF

# ----------------------------------------------------------------------------
# .gitignore — never commit the Firebase config file
# ----------------------------------------------------------------------------
if ! grep -qxF "app/google-services.json" .gitignore 2>/dev/null; then
  echo "app/google-services.json" >> .gitignore
fi

# ----------------------------------------------------------------------------
# CI workflow — decode the secret into app/google-services.json before build
# ----------------------------------------------------------------------------
cat > .github/workflows/android-build.yml << 'EOF'
name: Android CI

on:
  push:
    branches: [ "main" ]
  pull_request:
    branches: [ "main" ]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest

    steps:
      - name: Checkout
        uses: actions/checkout@v4

      - name: Set up JDK 17
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'

      - name: Write google-services.json
        run: echo "${{ secrets.GOOGLE_SERVICES_JSON_BASE64 }}" | base64 --decode > app/google-services.json

      - name: Install required Android SDK packages
        run: |
          yes | "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --licenses > /dev/null || true
          "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "platform-tools" "platforms;android-35" "build-tools;35.0.0"

      - name: Set up Gradle
        uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: '8.9'

      - name: Lint
        run: gradle lint

      - name: Unit tests
        run: gradle testDebugUnitTest

      - name: Assemble debug APK
        run: gradle assembleDebug

      - name: Upload debug APK
        uses: actions/upload-artifact@v4
        with:
          name: near-debug-apk
          path: app/build/outputs/apk/debug/app-debug.apk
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

**Milestone 2 — Gemini integration & personality.** Builds on Milestone 1
with:

- Firebase initialized at app startup, with App Check (debug provider in
  debug builds, Play Integrity in release builds).
- `AiService` interface + `GeminiAiService` implementation talking to
  Gemini through Firebase AI Logic (Gemini Developer API backend,
  `gemini-2.5-flash`).
- A central `PersonalityConfig` holding NEAR's system instruction.
- A working Chat screen: send a message, see NEAR's reply, with a typing
  indicator and inline error messages.
- A debug-only helper on the About screen that surfaces the Firebase App
  Check debug token, since this workflow has no Android Studio Logcat
  pane to read it from directly.

Still not implemented: multilingual handling, voice I/O, persistent
memory, device control, automation, security beyond App Check — all
later milestones.

## One-time setup this milestone needs

1. A Firebase project with an Android app registered as
   `com.near.assistant`, with the Gemini Developer API enabled via
   **Build > AI Logic**'s guided setup.
2. The downloaded `google-services.json`, base64-encoded and stored as
   the `GOOGLE_SERVICES_JSON_BASE64` GitHub repository secret — CI
   decodes it into `app/google-services.json` before building. This file
   is gitignored and never committed.
3. After your first build installs and you send a chat message, open the
   **About** screen and copy the App Check debug token shown there, then
   register it in the Firebase console under **Build > App Check > Apps
   > (NEAR) > Manage debug tokens**. Until that's done, Gemini requests
   will fail with an App Check error — this is expected, not a bug.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: install the APK, send a chat message. First time, expect an
  App Check error until the debug token is registered (see above); after
  that, NEAR should reply using the personality defined in
  `PersonalityConfig`.
EOF

echo ""
echo "Milestone 2 changes applied."
echo "Next: git add . && git commit -m 'Milestone 2: Gemini integration and personality' && git push"
