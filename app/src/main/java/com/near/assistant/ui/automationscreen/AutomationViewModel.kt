package com.near.assistant.ui.automationscreen

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.near.assistant.accessibility.NearAccessibilityService
import com.near.assistant.data.local.AppDatabase
import com.near.assistant.data.preferences.AutomationPreferences
import com.near.assistant.data.repository.AutomationLogItem
import com.near.assistant.data.repository.AutomationLogRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

class AutomationViewModel(application: Application) : AndroidViewModel(application) {
    private val preferences = AutomationPreferences(application)
    private val logRepository = AutomationLogRepository(
        AppDatabase.getInstance(application).automationLogDao()
    )

    private val _automationEnabled = MutableStateFlow(preferences.isEnabled())
    val automationEnabled: StateFlow<Boolean> = _automationEnabled.asStateFlow()

    val recentLog: StateFlow<List<AutomationLogItem>> = logRepository.recentEntries
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    fun setAutomationEnabled(enabled: Boolean) {
        preferences.setEnabled(enabled)
        _automationEnabled.value = enabled
    }

    fun isServiceConnected(): Boolean = NearAccessibilityService.instance != null

    fun clearLog() {
        viewModelScope.launch { logRepository.clear() }
    }
}
