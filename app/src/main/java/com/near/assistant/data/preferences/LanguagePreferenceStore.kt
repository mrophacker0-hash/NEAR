package com.near.assistant.data.preferences

import android.content.Context
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.near.assistant.core.LanguagePreference
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.dataStore by preferencesDataStore(name = "near_settings")

/**
 * Persists the user's chosen reply language across app restarts. This is
 * a settings preference, not conversation memory — Milestone 5 adds the
 * latter separately.
 */
class LanguagePreferenceStore(private val context: Context) {
    private val key = stringPreferencesKey("language_preference")

    val languagePreference: Flow<LanguagePreference> = context.dataStore.data.map { prefs ->
        LanguagePreference.entries.firstOrNull { it.name == prefs[key] } ?: LanguagePreference.AUTO
    }

    suspend fun setLanguagePreference(preference: LanguagePreference) {
        context.dataStore.edit { it[key] = preference.name }
    }
}
