#!/usr/bin/env bash
# ============================================================================
# NEAR — Milestone 7 setup script
#
# Run this INSIDE your existing ~/NEAR repo:
#   cd ~/NEAR
#   bash setup_milestone7.sh
#   git add .
#   git commit -m "Milestone 7: contacts and calling workflow"
#   git push
#
# What this adds:
#   - Contact search via READ_CONTACTS (dangerous, runtime-requested),
#     with duplicate names resolved conversationally (Gemini is handed
#     the candidate list and asks the user which one, rather than a
#     separate picker UI).
#   - Calling is confirmation-gated, for real this time: NEAR resolves
#     the contact, then shows an in-app confirm/cancel dialog with the
#     resolved name and number BEFORE anything happens. Confirming opens
#     the system dialer pre-filled (ACTION_DIAL) — NEAR never dials
#     directly (ACTION_CALL), so no CALL_PHONE permission is requested at
#     all. The user still has to tap Call themselves in the dialer: two
#     confirmation layers, not one.
#   - A real Permissions screen: shows Microphone and Contacts grant
#     status with Grant buttons, so this doesn't only surface the first
#     time a feature needs it mid-conversation.
# ============================================================================
set -euo pipefail

if [ ! -f "settings.gradle.kts" ]; then
  echo "This doesn't look like the NEAR repo root (no settings.gradle.kts found)."
  echo "cd into ~/NEAR first."
  exit 1
fi

echo "Applying Milestone 7 changes..."

mkdir -p app/src/main/java/com/near/assistant/ui/permissions

# ----------------------------------------------------------------------------
# Manifest — add READ_CONTACTS. Deliberately NOT adding CALL_PHONE:
# calling only ever opens the dialer (ACTION_DIAL), which needs no
# dangerous permission and still requires the user's own tap to dial.
# ----------------------------------------------------------------------------
cat > app/src/main/AndroidManifest.xml << 'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
    <uses-permission android:name="android.permission.RECORD_AUDIO" />
    <uses-permission android:name="android.permission.READ_CONTACTS" />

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
# Domain — add PlaceCall action, ContactResolution, PendingConfirmation
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/domain/model/NearAction.kt << 'EOF'
package com.near.assistant.domain.model

/**
 * Structured, typed actions the Action Engine can execute (brief §15).
 * Gemini can only ever request one of these by name and arguments via
 * function calling — it never executes anything directly.
 *
 * PlaceCall is the one sensitive action so far (brief: calls need
 * confirmation). It's handled specially in GeminiAiService: Gemini
 * requests it, NEAR resolves the contact first, then an in-app
 * confirmation dialog shows the resolved name and number before the
 * dialer opens — nothing is dialed automatically.
 */
sealed interface NearAction {
    data class OpenApp(val appName: String) : NearAction
    data class OpenSettings(val target: String) : NearAction
    data class OpenWebsite(val url: String) : NearAction
    data class WebSearch(val query: String) : NearAction
    data class CreateAlarm(val hour: Int, val minute: Int, val label: String?) : NearAction
    data class PlaceCall(val contactName: String) : NearAction
}

sealed interface ActionOutcome {
    data class Success(val message: String) : ActionOutcome
    data class Failure(val message: String) : ActionOutcome
}

/** Result of looking up a contact name against the Contacts provider. */
sealed interface ContactResolution {
    data class Found(val name: String, val phoneNumber: String) : ContactResolution
    data class Ambiguous(val candidates: List<String>) : ContactResolution
    data object NotFound : ContactResolution
    data object PermissionMissing : ContactResolution
}

/** A call awaiting the user's explicit in-app confirmation before dialing. */
data class PendingConfirmation(
    val action: NearAction.PlaceCall,
    val contactName: String,
    val phoneNumber: String
)
EOF

# ----------------------------------------------------------------------------
# Domain — validator gets a PlaceCall case; executor interface gains
# resolveCall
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
        is NearAction.PlaceCall ->
            if (action.contactName.isBlank()) "No contact name given." else null
    }
}
EOF

cat > app/src/main/java/com/near/assistant/domain/action/ActionExecutor.kt << 'EOF'
package com.near.assistant.domain.action

import com.near.assistant.domain.model.ActionOutcome
import com.near.assistant.domain.model.ContactResolution
import com.near.assistant.domain.model.NearAction

interface ActionExecutor {
    fun execute(action: NearAction): ActionOutcome

    /** Resolves a contact name for a pending call — does NOT dial anything. */
    fun resolveCall(contactName: String): ContactResolution
}
EOF

# ----------------------------------------------------------------------------
# Device layer — contact search and dialer launch
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/device/ContactResolver.kt << 'EOF'
package com.near.assistant.device

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.provider.ContactsContract
import androidx.core.content.ContextCompat

class ContactResolver(private val context: Context) {

    fun hasPermission(): Boolean =
        ContextCompat.checkSelfPermission(context, Manifest.permission.READ_CONTACTS) ==
            PackageManager.PERMISSION_GRANTED

    /** Returns matching (displayName, phoneNumber) pairs for a fuzzy name query. */
    fun search(query: String): List<Pair<String, String>> {
        if (!hasPermission()) return emptyList()

        val results = mutableListOf<Pair<String, String>>()
        val uri = ContactsContract.CommonDataKinds.Phone.CONTENT_URI
        val projection = arrayOf(
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
            ContactsContract.CommonDataKinds.Phone.NUMBER
        )
        val selection = "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} LIKE ?"
        val selectionArgs = arrayOf("%$query%")

        context.contentResolver.query(uri, projection, selection, selectionArgs, null)?.use { cursor ->
            val nameIndex = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
            val numberIndex = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.NUMBER)
            while (cursor.moveToNext()) {
                val name = cursor.getString(nameIndex) ?: continue
                val number = cursor.getString(numberIndex) ?: continue
                results.add(name to number)
            }
        }
        return results.distinctBy { it.first + it.second }
    }
}
EOF

cat > app/src/main/java/com/near/assistant/device/CallLauncher.kt << 'EOF'
package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.net.Uri

/**
 * Opens the system dialer pre-filled with a number — the ONLY calling
 * mechanism NEAR has. ACTION_DIAL needs no dangerous permission and
 * still requires the user to tap Call themselves in the dialer, which is
 * a second, OS-level confirmation layer on top of NEAR's own in-app
 * confirmation dialog.
 */
class CallLauncher(private val context: Context) {
    fun dial(phoneNumber: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$phoneNumber")).apply {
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
import com.near.assistant.domain.model.ContactResolution
import com.near.assistant.domain.model.NearAction

class AndroidActionExecutor(context: Context) : ActionExecutor {
    private val appLauncher = AppLauncher(context)
    private val settingsLauncher = SettingsLauncher(context)
    private val webLauncher = WebLauncher(context)
    private val alarmLauncher = AlarmLauncher(context)
    private val contactResolver = ContactResolver(context)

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
        is NearAction.PlaceCall ->
            // Calls must go through resolveCall() + an in-app confirmation
            // first; this path is a defensive fallback that should never
            // actually be reached (see GeminiAiService).
            ActionOutcome.Failure("Calls require confirmation first.")
    }

    override fun resolveCall(contactName: String): ContactResolution {
        if (!contactResolver.hasPermission()) return ContactResolution.PermissionMissing
        val matches = contactResolver.search(contactName)
        return when {
            matches.isEmpty() -> ContactResolution.NotFound
            matches.size == 1 -> ContactResolution.Found(matches[0].first, matches[0].second)
            else -> ContactResolution.Ambiguous(matches.map { "${it.first} (${it.second})" })
        }
    }
}
EOF

# ----------------------------------------------------------------------------
# AI layer — AiResult gets ConfirmationRequired; GeminiAiService gets
# place_call wired with the resolve-then-confirm branch
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ai/AiService.kt << 'EOF'
package com.near.assistant.ai

import com.near.assistant.domain.model.PendingConfirmation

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
    /** A sensitive action (currently: calling) needs the user's explicit confirmation before it runs. */
    data class ConfirmationRequired(val pending: PendingConfirmation) : AiResult
}
EOF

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
import com.near.assistant.domain.model.ContactResolution
import com.near.assistant.domain.model.NearAction
import com.near.assistant.domain.model.PendingConfirmation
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
 * executes anything itself.
 *
 * place_call is handled differently from the others: it's sensitive
 * (brief: calls need confirmation), and its confirmation needs to show
 * the RESOLVED contact (name + number), not just echo back whatever the
 * user typed — so NEAR resolves the contact first, then returns
 * AiResult.ConfirmationRequired instead of completing the normal
 * function-response round trip. The actual dial only happens after the
 * user taps Confirm in the UI (see ChatViewModel), using a separate,
 * permission-free dialer-only launcher.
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
                ),
                FunctionDeclaration(
                    name = "place_call",
                    description = "Looks up a contact and prepares a phone call. The user ALWAYS sees an " +
                        "explicit confirmation prompt showing the resolved name and number before anything " +
                        "is dialed — do not ask for confirmation yourself in words, the app handles that.",
                    parameters = mapOf(
                        "contact_name" to Schema.string("The contact's name as the user said it.")
                    )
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
                val action = functionCall.toNearActionOrNull()

                if (action is NearAction.PlaceCall) {
                    when (val resolution = actionExecutor.resolveCall(action.contactName)) {
                        is ContactResolution.Found -> {
                            return AiResult.ConfirmationRequired(
                                PendingConfirmation(action, resolution.name, resolution.phoneNumber)
                            )
                        }
                        is ContactResolution.Ambiguous -> {
                            response = chat.sendMessage(
                                functionResponseContent(
                                    functionCall.name,
                                    success = false,
                                    message = "Multiple contacts match: " +
                                        "${resolution.candidates.joinToString(", ")}. " +
                                        "Ask the user which one they mean."
                                )
                            )
                        }
                        ContactResolution.NotFound -> {
                            response = chat.sendMessage(
                                functionResponseContent(
                                    functionCall.name,
                                    success = false,
                                    message = "No contact found matching \"${action.contactName}\"."
                                )
                            )
                        }
                        ContactResolution.PermissionMissing -> {
                            response = chat.sendMessage(
                                functionResponseContent(
                                    functionCall.name,
                                    success = false,
                                    message = "Contacts permission isn't granted. Tell the user to grant " +
                                        "it on the Permissions screen."
                                )
                            )
                        }
                    }
                } else {
                    val resultJson = runAction(functionCall)
                    response = chat.sendMessage(
                        content(role = "user") {
                            part(FunctionResponsePart(functionCall.name, resultJson))
                        }
                    )
                }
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

    private fun functionResponseContent(functionName: String, success: Boolean, message: String): Content =
        content(role = "user") {
            part(
                FunctionResponsePart(
                    functionName,
                    JsonObject(
                        mapOf(
                            "status" to JsonPrimitive(if (success) "success" else "failure"),
                            "message" to JsonPrimitive(message)
                        )
                    )
                )
            )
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
        "place_call" -> args["contact_name"]?.jsonPrimitive?.contentOrNull?.let { NearAction.PlaceCall(it) }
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
# Personality — mention calling + its built-in confirmation step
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

        You can also look up a contact and prepare a call. When you do,
        the app itself shows the user an explicit confirmation prompt
        with the resolved name and number before anything is dialed — you
        do NOT need to ask "are you sure?" yourself in words, that's
        handled separately. If multiple contacts match, you'll be given
        the list of candidates — ask the user which one they mean rather
        than guessing. If no contact is found, say so plainly.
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
# Chat ViewModel — handle ConfirmationRequired, confirm/cancel call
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
 * Milestone 7: calling is confirmation-gated. When Gemini requests
 * place_call and a contact resolves to exactly one match, sendMessage()
 * surfaces a PendingConfirmation instead of dialing — confirmPendingCall
 * is the only path that actually opens the dialer, and it's only ever
 * reachable from the user tapping Confirm in the UI dialog.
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
# Chat screen — add the confirm-call dialog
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
                TextButton(onClick = viewModel::confirmPendingCall) { Text("Call") }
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
# Permissions screen — real dashboard: Microphone + Contacts
# ----------------------------------------------------------------------------
cat > app/src/main/java/com/near/assistant/ui/permissions/PermissionsScreen.kt << 'EOF'
package com.near.assistant.ui.permissions

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat

private fun isGranted(context: Context, permission: String): Boolean =
    ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

@Composable
fun PermissionsScreen() {
    val context = LocalContext.current
    var micGranted by remember { mutableStateOf(isGranted(context, Manifest.permission.RECORD_AUDIO)) }
    var contactsGranted by remember { mutableStateOf(isGranted(context, Manifest.permission.READ_CONTACTS)) }

    val micLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted -> micGranted = granted }

    val contactsLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted -> contactsGranted = granted }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Permissions", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "What NEAR can access and why.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp)
        )

        PermissionRow(
            title = "Microphone",
            description = "Used for voice input (tap the mic in Chat to talk instead of typing).",
            granted = micGranted,
            onGrantClick = { micLauncher.launch(Manifest.permission.RECORD_AUDIO) }
        )
        HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))

        PermissionRow(
            title = "Contacts",
            description = "Used to find a contact's number when you ask NEAR to call someone. " +
                "Calls always need your confirmation first — NEAR only opens the dialer, never dials directly.",
            granted = contactsGranted,
            onGrantClick = { contactsLauncher.launch(Manifest.permission.READ_CONTACTS) }
        )
        HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))

        TextButton(
            onClick = {
                micGranted = isGranted(context, Manifest.permission.RECORD_AUDIO)
                contactsGranted = isGranted(context, Manifest.permission.READ_CONTACTS)
            },
            modifier = Modifier.padding(top = 8.dp)
        ) {
            Text("Refresh (after granting from system Settings)")
        }
    }
}

@Composable
private fun PermissionRow(
    title: String,
    description: String,
    granted: Boolean,
    onGrantClick: () -> Unit
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(modifier = Modifier.weight(1f)) {
            Text(text = title, style = MaterialTheme.typography.titleMedium)
            Text(text = description, style = MaterialTheme.typography.bodyMedium)
            Text(
                text = if (granted) "Granted" else "Not granted",
                style = MaterialTheme.typography.labelLarge,
                color = if (granted) {
                    MaterialTheme.colorScheme.primary
                } else {
                    MaterialTheme.colorScheme.error
                }
            )
        }
        if (!granted) {
            Button(onClick = onGrantClick, modifier = Modifier.padding(start = 8.dp)) {
                Text("Grant")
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

**Milestone 7 — Contacts and calling workflow.** Builds on Milestones
1–6 with:

- Contact search via `READ_CONTACTS` (dangerous, runtime-requested).
  Duplicate names are resolved conversationally — Gemini gets the
  candidate list and asks the user which one, rather than a separate
  picker screen.
- Calling is genuinely confirmation-gated now (the first sensitive
  action per the brief): NEAR resolves the contact, then shows an
  in-app Confirm/Cancel dialog with the resolved name and number before
  anything happens. Confirming opens the system dialer pre-filled
  (`ACTION_DIAL`) — NEAR never dials directly (`ACTION_CALL`), so no
  `CALL_PHONE` permission is requested at all. The user still has to tap
  Call themselves in the dialer: two confirmation layers, not one.
- A real **Permissions** screen: Microphone and Contacts grant status
  with Grant buttons, serving as a dashboard rather than only surfacing
  permission needs mid-conversation.

Still not implemented: screen automation/accessibility, security beyond
App Check and memory toggles, background monitoring — later milestones.

## Permissions this milestone adds

- `READ_CONTACTS` — requested at runtime, used only for contact search.
- Deliberately NOT added: `CALL_PHONE`. Calling always goes through the
  system dialer (`ACTION_DIAL`), which needs no dangerous permission.

## Building

Still fully remote: push to `main`, GitHub Actions lints, unit-tests, and
assembles a debug APK, uploaded as the `near-debug-apk` artifact.

## Testing this milestone

- CI must go green with the APK artifact attached.
- On-device: grant Contacts permission (via Permissions screen or when
  prompted), then in Chat try "call mom" (or any contact name) — NEAR
  should resolve it and show a Confirm/Cancel dialog with the actual
  name and number. Confirming should open the dialer pre-filled; you
  still have to tap Call yourself. Try a name matching multiple contacts
  and confirm NEAR asks which one. Try a name matching none and confirm
  NEAR says so plainly.
EOF

echo ""
echo "Milestone 7 changes applied."
echo "Next: git add . && git commit -m 'Milestone 7: contacts and calling workflow' && git push"
