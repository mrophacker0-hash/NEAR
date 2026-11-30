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
