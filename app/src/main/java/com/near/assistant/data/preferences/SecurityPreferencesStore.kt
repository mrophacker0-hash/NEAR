package com.near.assistant.data.preferences

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.securityDataStore by preferencesDataStore(name = "near_security_settings")

data class SecurityPreferences(
    val requireBiometricForSensitiveActions: Boolean = true
)

class SecurityPreferencesStore(private val context: Context) {
    private val key = booleanPreferencesKey("require_biometric")

    val preferences: Flow<SecurityPreferences> = context.securityDataStore.data.map { prefs ->
        SecurityPreferences(requireBiometricForSensitiveActions = prefs[key] ?: true)
    }

    suspend fun setRequireBiometric(enabled: Boolean) {
        context.securityDataStore.edit { it[key] = enabled }
    }
}
