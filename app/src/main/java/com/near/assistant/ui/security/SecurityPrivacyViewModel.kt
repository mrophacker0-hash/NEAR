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
