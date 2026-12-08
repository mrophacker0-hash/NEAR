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
