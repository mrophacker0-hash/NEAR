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
