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
