package com.near.assistant.ui.security

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.data.preferences.MemoryPreferences
import com.near.assistant.data.preferences.MemoryPreferencesStore
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

class SecurityPrivacyViewModel(application: Application) : AndroidViewModel(application) {
    private val store = MemoryPreferencesStore(application)

    val memoryPreferences: StateFlow<MemoryPreferences> = store.preferences
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), MemoryPreferences())

    fun setPersistConversation(enabled: Boolean) {
        viewModelScope.launch { store.setPersistConversation(enabled) }
    }

    fun setAllowLongTermMemory(enabled: Boolean) {
        viewModelScope.launch { store.setAllowLongTermMemory(enabled) }
    }
}
