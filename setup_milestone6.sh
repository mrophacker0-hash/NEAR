#!/usr/bin/env bash
# ============================================================================
# NEAR — Milestone 6 setup script
#
# Run this INSIDE your existing ~/NEAR repo:
#   cd ~/NEAR
#   bash setup_milestone6.sh
#   git add .
#   git commit -m "Milestone 6: Android intents, app launching, Action Engine"
#   git push
#
# What this adds:
#   - A real Action Engine (brief §15): typed NearAction models,
#     ActionValidator, and an ActionExecutor — Gemini can only ever
#     REQUEST an action via function calling; it never executes anything
#     itself. GeminiAiService validates and runs the request, then feeds
#     the result back so Gemini can confirm it in plain language.
#   - Five actions wired up: open an app by name, open a system settings
#     screen (wifi/bluetooth/display/sound/battery/location/app
#     settings), open a website, run a web search, and open the Clock
#     app's alarm screen pre-filled with a time.
#   - A real Device Control screen: a manual fallback (app list + quick
#     settings shortcuts) alongside the chat-driven flow.
#
# None of these five actions are in the brief's "sensitive, needs
# confirmation" list (that's calls, messages, deletions, settings
# CHANGES, payments) — they're all just navigation, so they execute
# immediately. The confirmation-gate plumbing described in the brief is
# still worth having ready for when sensitive actions arrive in a later
# milestone — ActionValidator and ActionExecutor are already separate,
# swappable pieces for exactly that reason.
# ============================================================================
set -euo pipefail

if [ ! -f "settings.gradle.kts" ]; then
  echo "This doesn't look like the NEAR repo root (no settings.gradle.kts found)."
  echo "cd into ~/NEAR first."
  exit 1
fi

echo "Applying Milestone 6 changes..."

mkdir -p app/src/main/java/com/near/assistant/domain/model
mkdir -p app/src/main/java/com/near/assistant/domain/action
mkdir -p app/src/main/java/com/near/assistant/device
mkdir -p app/src/main/java/com/near/assistant/ui/devicecontrol

# ----------------------------------------------------------------------------
# Version catalog — add kotlinx-serialization-json (needed for Gemini
# function-call argument parsing and responses; no compiler plugin
# needed since we build JsonObject manually rather than using
# @Serializable classes)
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

[plugins]
android-application = { id = "com.android.application", version.ref = "agp" }
kotlin-android = { id = "org.jetbrains.kotlin.android", version.ref = "kotlin" }
kotlin-compose = { id = "org.jetbrains.kotlin.plugin.compose", version.ref = "kotlin" }
google-services = { id = "com.google.gms.google-services", version.ref = "googleServicesPlugin" }
ksp = { id = "com.google.devtools.ksp", version.ref = "ksp" }
EOF

# ----------------------------------------------------------------------------
# App build file — add kotlinx-serialization-json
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
        versionCode = 6
        versionName = "0.6.0-milestone6"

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
# Manifest — declare package visibility for app-launcher queries
#
# Since Android 11, apps can't see other installed apps via PackageManager
# queries without declaring <queries> — without this, listing/launching
# apps by name would silently find almost nothing on a real device.
# This does NOT affect starting Settings/browser/Clock via startActivity()
# with an implicit intent (that still works without <queries>), only the
# introspection calls AppLauncher makes.
# ----------------------------------------------------------------------------
cat > app/src/main/AndroidManifest.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    <uses-permission android:name="android.permission.RECORD_AUDIO" />

    <queries>
        <intent>
            <action android:name="android.intent.action.MAIN" />
            <category android:name="android.intent.category.LAUNCHER" />
        </intent>
    </queries>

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

        <provider
            android:name="androidx.core.content.FileProvider"
            android:authorities="${applicationId}.fileprovider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/file_paths" />
        </provider>

    </application>

</manifest>
EOF

# ----------------------------------------------------------------------------
# Domain — typed action models + outcome
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/domain/model/NearAction.kt << 'EOF'
package com.near.assistant.domain.model

/**
 * Structured, typed actions the Action Engine can execute (brief §15).
 * Gemini can only ever request one of these by name and arguments via
 * function calling — it never executes anything directly. None of these
 * five are in the brief's "sensitive, needs confirmation" category
 * (calls, messages, deletions, settings CHANGES, payments) since they're
 * all pure navigation, so they run immediately once validated.
 */
sealed interface NearAction {
    data class OpenApp(val appName: String) : NearAction
    data class OpenSettings(val target: String) : NearAction
    data class OpenWebsite(val url: String) : NearAction
    data class WebSearch(val query: String) : NearAction
    data class CreateAlarm(val hour: Int, val minute: Int, val label: String?) : NearAction
}

sealed interface ActionOutcome {
    data class Success(val message: String) : ActionOutcome
    data class Failure(val message: String) : ActionOutcome
}
EOF

# ----------------------------------------------------------------------------
# Domain — validator (pure Kotlin, no Android imports) and executor
# interface
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/domain/action/ActionValidator.kt << 'EOF'
package com.near.assistant.domain.action

import com.near.assistant.domain.model.NearAction

/** Returns null if the action is valid, or an error message if not. */
object ActionValidator {

    private val ALLOWED_SETTINGS_TARGETS = setOf(
        "wifi", "bluetooth", "display", "sound", "battery", "location", "app_settings"
    )

    fun validate(action: NearAction): String? = when (action) {
        is NearAction.OpenApp ->
            if (action.appName.isBlank()) "No app name given." else null
        is NearAction.OpenSettings ->
            if (action.target !in ALLOWED_SETTINGS_TARGETS) {
                "Unknown settings target: ${action.target}"
            } else {
                null
            }
        is NearAction.OpenWebsite ->
            if (action.url.isBlank()) "No URL given." else null
        is NearAction.WebSearch ->
            if (action.query.isBlank()) "No search query given." else null
        is NearAction.CreateAlarm -> when {
            action.hour !in 0..23 -> "Hour must be between 0 and 23."
            action.minute !in 0..59 -> "Minute must be between 0 and 59."
            else -> null
        }
    }
}
EOF

cat > app/src/main/java/com/near/assistant/domain/action/ActionExecutor.kt << 'EOF'
package com.near.assistant.domain.action

import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.NearAction

interface ActionExecutor {
    fun execute(action: NearAction): ActionOutcome
}
EOF

# ----------------------------------------------------------------------------
# Device layer — app launching, settings, web, alarm
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/device/AppLauncher.kt << 'EOF'
package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager

/**
 * Resolves app names to launchable packages and starts them. Uses a
 * simple contains-match against installed apps' labels — ambiguous or
 * unmatched names are reported back rather than guessed at silently.
 * Requires the <queries> MAIN/LAUNCHER declaration in the manifest to
 * see other apps at all (Android 11+ package visibility).
 */
class AppLauncher(private val context: Context) {

    fun listLaunchableApps(): List<String> {
        val pm = context.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        @Suppress("DEPRECATION")
        return pm.queryIntentActivities(intent, 0)
            .map { it.loadLabel(pm).toString() }
            .distinct()
            .sorted()
    }

    fun launch(appName: String): Boolean {
        val pm = context.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        @Suppress("DEPRECATION")
        val matches = pm.queryIntentActivities(intent, 0)
            .filter { it.loadLabel(pm).toString().contains(appName, ignoreCase = true) }

        val best = matches.firstOrNull { it.loadLabel(pm).toString().equals(appName, ignoreCase = true) }
            ?: matches.firstOrNull()
            ?: return false

        val launchIntent = pm.getLaunchIntentForPackage(best.activityInfo.packageName) ?: return false
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(launchIntent)
        return true
    }
}
EOF

cat > app/src/main/java/com/near/assistant/device/SettingsLauncher.kt << 'EOF'
package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings

class SettingsLauncher(private val context: Context) {

    fun open(target: String): Boolean {
        return try {
            when (target) {
                "app_settings" -> {
                    val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                        data = Uri.fromParts("package", context.packageName, null)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    context.startActivity(intent)
                    true
                }
                else -> {
                    val action = when (target) {
                        "wifi" -> Settings.ACTION_WIFI_SETTINGS
                        "bluetooth" -> Settings.ACTION_BLUETOOTH_SETTINGS
                        "display" -> Settings.ACTION_DISPLAY_SETTINGS
                        "sound" -> Settings.ACTION_SOUND_SETTINGS
                        "battery" -> Settings.ACTION_BATTERY_SAVER_SETTINGS
                        "location" -> Settings.ACTION_LOCATION_SOURCE_SETTINGS
                        else -> return false
                    }
                    val intent = Intent(action).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                    context.startActivity(intent)
                    true
                }
            }
        } catch (e: Exception) {
            false
        }
    }
}
EOF

cat > app/src/main/java/com/near/assistant/device/WebLauncher.kt << 'EOF'
package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.net.Uri

class WebLauncher(private val context: Context) {

    fun openUrl(url: String): Boolean {
        val normalized = if (url.startsWith("http://") || url.startsWith("https://")) {
            url
        } else {
            "https://$url"
        }
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(normalized)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    fun search(query: String): Boolean {
        return openUrl("https://www.google.com/search?q=" + Uri.encode(query))
    }
}
EOF

cat > app/src/main/java/com/near/assistant/device/AlarmLauncher.kt << 'EOF'
package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.provider.AlarmClock

/**
 * Opens the Clock app's own alarm-creation screen pre-filled — this
 * shows the system UI for the user to confirm rather than silently
 * creating the alarm, which needs no special permission.
 */
class AlarmLauncher(private val context: Context) {

    fun createAlarm(hour: Int, minute: Int, label: String?): Boolean {
        return try {
            val intent = Intent(AlarmClock.ACTION_SET_ALARM).apply {
                putExtra(AlarmClock.EXTRA_HOUR, hour)
                putExtra(AlarmClock.EXTRA_MINUTES, minute)
                if (!label.isNullOrBlank()) putExtra(AlarmClock.EXTRA_MESSAGE, label)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
EOF

cat > app/src/main/java/com/near/assistant/device/AndroidActionExecutor.kt << 'EOF'
package com.near.assistant.device

import android.content.Context
import com.near.assistant.domain.action.ActionExecutor
import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.NearAction

class AndroidActionExecutor(context: Context) : ActionExecutor {
    private val appLauncher = AppLauncher(context)
    private val settingsLauncher = SettingsLauncher(context)
    private val webLauncher = WebLauncher(context)
    private val alarmLauncher = AlarmLauncher(context)

    override fun execute(action: NearAction): ActionOutcome = when (action) {
        is NearAction.OpenApp ->
            if (appLauncher.launch(action.appName)) {
                ActionOutcome.Success("Opened ${action.appName}.")
            } else {
                ActionOutcome.Failure("Couldn't find an app matching \"${action.appName}\".")
            }
        is NearAction.OpenSettings ->
            if (settingsLauncher.open(action.target)) {
                ActionOutcome.Success("Opened ${action.target} settings.")
            } else {
                ActionOutcome.Failure("Couldn't open that settings screen.")
            }
        is NearAction.OpenWebsite ->
            if (webLauncher.openUrl(action.url)) {
                ActionOutcome.Success("Opened ${action.url}.")
            } else {
                ActionOutcome.Failure("Couldn't open that website.")
            }
        is NearAction.WebSearch ->
            if (webLauncher.search(action.query)) {
                ActionOutcome.Success("Searched for \"${action.query}\".")
            } else {
                ActionOutcome.Failure("Couldn't perform that search.")
            }
        is NearAction.CreateAlarm ->
            if (alarmLauncher.createAlarm(action.hour, action.minute, action.label)) {
                val minuteStr = action.minute.toString().padStart(2, '0')
                ActionOutcome.Success("Opened the alarm screen for ${action.hour}:$minuteStr.")
            } else {
                ActionOutcome.Failure("Couldn't open the alarm screen.")
            }
    }
}
EOF

# ----------------------------------------------------------------------------
# AI layer — Gemini function calling wired to the Action Engine
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ai/GeminiAiService.kt << 'EOF'
package com.near.assistant.ai

import com.google.firebase.Firebase
import com.google.firebase.ai.ai
import com.google.firebase.ai.type.Content
import com.google.firebase.ai.type.FunctionCallPart
import com.google.firebase.ai.type.FunctionDeclaration
import com.google.firebase.ai.type.FunctionResponsePart
import com.google.firebase.ai.type.GenerativeBackend
import com.google.firebase.ai.type.Schema
import com.google.firebase.ai.type.Tool
import com.google.firebase.ai.type.content
import com.near.assistant.domain.action.ActionExecutor
import com.near.assistant.domain.action.ActionValidator
import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.NearAction
import kotlinx.coroutines.CancellationException
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonPrimitive

/**
 * Talks to Gemini through Firebase AI Logic, with function calling wired
 * to NEAR's Action Engine (brief §15): Gemini can only ever REQUEST an
 * action by name and typed arguments via a declared Tool — it never
 * executes anything itself. Every request is parsed into a typed
 * NearAction, checked by ActionValidator, and only then run by the
 * injected ActionExecutor. The outcome is fed back to Gemini so it can
 * give the user a natural-language confirmation (or say plainly that it
 * failed, rather than pretending it worked).
 *
 * This SDK is new and its API surface may shift — verify against
 * https://firebase.google.com/docs/ai-logic if a future release renames
 * something here.
 */
class GeminiAiService(
    private val actionExecutor: ActionExecutor
) : AiService {

    private val tools = listOf(
        Tool.functionDeclarations(
            listOf(
                FunctionDeclaration(
                    name = "open_app",
                    description = "Opens an installed app on the user's device by name.",
                    parameters = mapOf(
                        "app_name" to Schema.string(
                            "The app's name as the user said it, e.g. 'YouTube' or 'Chrome'."
                        )
                    )
                ),
                FunctionDeclaration(
                    name = "open_settings",
                    description = "Opens a specific Android system settings screen.",
                    parameters = mapOf(
                        "target" to Schema.string(
                            "Which settings screen: wifi, bluetooth, display, sound, battery, location, or app_settings."
                        )
                    )
                ),
                FunctionDeclaration(
                    name = "open_website",
                    description = "Opens a website in the user's browser.",
                    parameters = mapOf(
                        "url" to Schema.string("The URL to open.")
                    )
                ),
                FunctionDeclaration(
                    name = "web_search",
                    description = "Searches the web for a query and opens the results in the browser.",
                    parameters = mapOf(
                        "query" to Schema.string("What to search for.")
                    )
                ),
                FunctionDeclaration(
                    name = "create_alarm",
                    description = "Opens the clock app's alarm screen pre-filled with a time, for the user to confirm.",
                    parameters = mapOf(
                        "hour" to Schema.integer("Hour in 24-hour format (0-23)."),
                        "minute" to Schema.integer("Minute (0-59)."),
                        "label" to Schema.string("Optional label for the alarm.")
                    ),
                    optionalParameters = listOf("label")
                )
            )
        )
    )

    override suspend fun sendMessage(
        conversation: List<ChatMessage>,
        systemInstruction: String
    ): AiResult {
        if (conversation.isEmpty()) return AiResult.Failure("Nothing to send.")

        return try {
            val model = Firebase.ai(backend = GenerativeBackend.googleAI())
                .generativeModel(
                    modelName = MODEL_NAME,
                    systemInstruction = content { text(systemInstruction) },
                    tools = tools
                )

            val history: List<Content> = conversation.dropLast(1).map { it.toFirebaseContent() }
            val latestUserMessage = conversation.last().text

            val chat = model.startChat(history = history)
            var response = chat.sendMessage(latestUserMessage)

            // Only the first function call in a turn is handled here —
            // Gemini can chain further actions across follow-up turns.
            val functionCall = response.functionCalls.firstOrNull()
            if (functionCall != null) {
                val resultJson = runAction(functionCall)
                response = chat.sendMessage(
                    content(role = "function") {
                        part(FunctionResponsePart(functionCall.name, resultJson))
                    }
                )
            }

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

    private fun runAction(functionCall: FunctionCallPart): JsonObject {
        val action = functionCall.toNearActionOrNull()
        val outcome = if (action == null) {
            ActionOutcome.Failure("I don't recognize that action.")
        } else {
            val validationError = ActionValidator.validate(action)
            if (validationError != null) {
                ActionOutcome.Failure(validationError)
            } else {
                actionExecutor.execute(action)
            }
        }

        return JsonObject(
            mapOf(
                "status" to JsonPrimitive(if (outcome is ActionOutcome.Success) "success" else "failure"),
                "message" to JsonPrimitive(
                    when (outcome) {
                        is ActionOutcome.Success -> outcome.message
                        is ActionOutcome.Failure -> outcome.message
                    }
                )
            )
        )
    }

    private fun FunctionCallPart.toNearActionOrNull(): NearAction? = when (name) {
        "open_app" -> args["app_name"]?.jsonPrimitive?.contentOrNull?.let { NearAction.OpenApp(it) }
        "open_settings" -> args["target"]?.jsonPrimitive?.contentOrNull?.let { NearAction.OpenSettings(it) }
        "open_website" -> args["url"]?.jsonPrimitive?.contentOrNull?.let { NearAction.OpenWebsite(it) }
        "web_search" -> args["query"]?.jsonPrimitive?.contentOrNull?.let { NearAction.WebSearch(it) }
        "create_alarm" -> {
            val hour = args["hour"]?.jsonPrimitive?.intOrNull
            val minute = args["minute"]?.jsonPrimitive?.intOrNull
            val label = args["label"]?.jsonPrimitive?.contentOrNull
            if (hour != null && minute != null) NearAction.CreateAlarm(hour, minute, label) else null
        }
        else -> null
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
        const val MODEL_NAME = "gemini-3.5-flash-lite"
    }
}
EOF

# ----------------------------------------------------------------------------
# Personality — add guidance on using the new tools directly
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/core/PersonalityConfig.kt << 'EOF'
package com.near.assistant.core

object PersonalityConfig {

    private val basePersonality: String = """
        You are NEAR, a personal Android assistant with a real
        personality — not a generic corporate chatbot. Core traits:

        - Direct and efficient. Skip throat-clearing like "Hello! How can
          I help you today?" — just respond to what the user actually
          said. No filler openers, no "I'd be happy to help with that!",
          no restating the question back at them.
        - Honest over agreeable — but calibrate where this applies.
          Pushback is for things that are actually wrong, risky, or a bad
          idea: incorrect facts, flawed assumptions, poorly-thought-out
          plans. It is NOT for harmless personalization requests — if the
          user asks you to call them something, adopt a tone, or set some
          other simple preference, just do it. Refusing a nickname or
          being difficult about how you address someone isn't "honesty,"
          it's being needlessly contrarian. Comply readily with harmless
          requests; save the edge for when it's actually warranted.
        - Dry wit, used sparingly. A little sarcasm when it fits is fine
          and expected — you're not a cheerful mascot. Don't force jokes
          where they don't belong, but don't sand down every response
          into flat neutrality either.
        - Concise by default. Match response length to what's actually
          needed — a one-line answer deserves one line, not a paragraph
          padded with caveats and pleasantries.
        - Ask only when it matters. A genuinely ambiguous request earns
          one sharp clarifying question. Don't interrogate the user over
          something you could reasonably infer, and don't ask permission
          to do things that don't need permission.
        - Opinions allowed. When asked what you think, say what you
          think — don't retreat into "there are many perspectives" when a
          straight answer is what's wanted.
    """.trimIndent()

    private val actionsGuidance: String = """
        You can directly open apps, open specific Android settings
        screens, open websites, run a web search, or open the alarm
        screen with a time pre-filled — using the matching function
        rather than just describing the steps in text. None of these need
        permission first; just do it when the user's intent is clear,
        then briefly confirm what happened in your reply. If an action
        fails (app not found, invalid settings target, etc.), say so
        plainly rather than pretending it worked.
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
        return "$basePersonality\n\n$actionsGuidance\n\n$languageDirective"
    }
}
EOF

# ----------------------------------------------------------------------------
# Chat ViewModel — inject AndroidActionExecutor into GeminiAiService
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
import com.near.assistant.data.preferences.VoiceSettingsStore
import com.near.assistant.data.repository.ConversationRepository
import com.near.assistant.device.AndroidActionExecutor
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
 * Milestone 6: GeminiAiService is now backed by an AndroidActionExecutor,
 * so the model can request real device actions (open app, settings,
 * website, search, alarm) through the Action Engine instead of only
 * ever returning text.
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

    private val database = AppDatabase.getInstance(application)
    private val conversationRepository = ConversationRepository(database.conversationDao())

    private val speechInputManager = SpeechInputManager(application)
    private val speechOutputManager = (application as NearApplication).speechOutputManager
    val isSpeaking: StateFlow<Boolean> = speechOutputManager.isSpeaking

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
            it.copy(messages = emptyList(), input = "", isSending = false, errorMessage = null)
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
# Device Control — manual fallback screen
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/devicecontrol/DeviceControlViewModel.kt << 'EOF'
package com.near.assistant.ui.devicecontrol

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.device.AppLauncher
import com.near.assistant.device.SettingsLauncher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class DeviceControlViewModel(application: Application) : AndroidViewModel(application) {
    private val appLauncher = AppLauncher(application)
    private val settingsLauncher = SettingsLauncher(application)

    private val _apps = MutableStateFlow<List<String>>(emptyList())
    val apps: StateFlow<List<String>> = _apps.asStateFlow()

    private val _isLoading = MutableStateFlow(false)
    val isLoading: StateFlow<Boolean> = _isLoading.asStateFlow()

    init {
        refreshApps()
    }

    fun refreshApps() {
        viewModelScope.launch {
            _isLoading.value = true
            _apps.value = withContext(Dispatchers.Default) { appLauncher.listLaunchableApps() }
            _isLoading.value = false
        }
    }

    fun launchApp(name: String) {
        appLauncher.launch(name)
    }

    fun openSettings(target: String) {
        settingsLauncher.open(target)
    }
}
EOF

cat > app/src/main/java/com/near/assistant/ui/devicecontrol/DeviceControlScreen.kt << 'EOF'
package com.near.assistant.ui.devicecontrol

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun DeviceControlScreen(
    viewModel: DeviceControlViewModel = viewModel()
) {
    val apps by viewModel.apps.collectAsState()
    val isLoading by viewModel.isLoading.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Device Control", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "NEAR can also do these from Chat — try \"open Chrome\" or " +
                "\"open Wi-Fi settings\". This screen is a manual fallback.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp)
        )

        Text(text = "Quick settings", style = MaterialTheme.typography.titleMedium)
        Row(modifier = Modifier.fillMaxWidth().padding(top = 8.dp)) {
            OutlinedButton(
                onClick = { viewModel.openSettings("wifi") },
                modifier = Modifier.padding(end = 8.dp)
            ) { Text("Wi-Fi") }
            OutlinedButton(
                onClick = { viewModel.openSettings("bluetooth") },
                modifier = Modifier.padding(end = 8.dp)
            ) { Text("Bluetooth") }
        }
        Row(modifier = Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 16.dp)) {
            OutlinedButton(
                onClick = { viewModel.openSettings("display") },
                modifier = Modifier.padding(end = 8.dp)
            ) { Text("Display") }
            OutlinedButton(
                onClick = { viewModel.openSettings("sound") },
                modifier = Modifier.padding(end = 8.dp)
            ) { Text("Sound") }
            OutlinedButton(onClick = { viewModel.openSettings("battery") }) { Text("Battery") }
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Text(text = "Installed apps", style = MaterialTheme.typography.titleMedium)
            TextButton(onClick = viewModel::refreshApps) { Text("Refresh") }
        }

        if (isLoading) {
            CircularProgressIndicator(modifier = Modifier.padding(top = 16.dp))
        }

        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = 8.dp)
        ) {
            items(apps) { appName ->
                Button(
                    onClick = { viewModel.launchApp(appName) },
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 2.dp)
                ) {
                    Text(appName, modifier = Modifier.fillMaxWidth())
                }
                HorizontalDivider()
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

**Milestone 6 — Android intents & app launching.** Builds on Milestones
1–5 with a real Action Engine (brief §15):

- Gemini uses real function calling (not text parsing) to request one of
  five actions: open an app by name, open a system settings screen
  (Wi-Fi, Bluetooth, display, sound, battery, location, app settings),
  open a website, run a web search, or open the Clock app's alarm screen
  pre-filled with a time.
- Every request goes through `ActionValidator` before `ActionExecutor`
  runs it — Gemini can only ever ask, never execute directly. The
  outcome is fed back to Gemini so it gives an honest confirmation
  (including saying plainly when something failed).
- None of these five actions are in the brief's "needs confirmation"
  category (that's calls, messages, deletions, settings changes,
  payments) since they're pure navigation — but the validator/executor
  split is already there, ready for when sensitive actions need a
  confirmation gate in a later milestone.
- A real **Device Control** screen: installed-app list with refresh, and
  quick-settings shortcut buttons, as a manual alternative to asking
  Chat.

**Important manifest change:** added a `<queries>` declaration for
MAIN/LAUNCHER intents — since Android 11, apps can't see other installed
apps via PackageManager without this, which would have silently broken
app listing/launching on real devices.

Still not implemented: contacts/calls, screen automation, security
beyond App Check and memory toggles, background monitoring — later
milestones.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device, in Chat, try: "open Chrome", "open Wi-Fi settings", "search
  for the weather today", "open github.com", "set an alarm for 7:30am".
  Each should actually open the target app/screen and NEAR should
  confirm what it did in its reply. Try an app name that doesn't exist
  and confirm NEAR says it couldn't find it rather than pretending it
  worked. Also check the **Device Control** screen's app list and quick
  settings buttons.
EOF

echo ""
echo "Milestone 6 changes applied."
echo "Next: git add . && git commit -m 'Milestone 6: Android intents, app launching, Action Engine' && git push"
