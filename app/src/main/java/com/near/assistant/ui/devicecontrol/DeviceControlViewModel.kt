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
