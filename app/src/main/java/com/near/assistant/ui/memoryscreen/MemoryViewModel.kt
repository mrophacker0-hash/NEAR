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
