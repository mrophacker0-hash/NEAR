package com.near.assistant.data.preferences

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.memoryDataStore by preferencesDataStore(name = "near_memory_settings")

data class MemoryPreferences(
    val persistConversation: Boolean = true,
    val allowLongTermMemory: Boolean = true
)

/**
 * Controls for what NEAR is allowed to remember (brief §7: "Configure
 * what NEAR is allowed to remember"). Turning persistConversation off
 * doesn't delete anything already saved — it just stops saving new
 * turns. Turning allowLongTermMemory off stops adding new facts but
 * leaves existing ones in place until explicitly deleted.
 */
class MemoryPreferencesStore(private val context: Context) {
    private val persistConversationKey = booleanPreferencesKey("persist_conversation")
    private val allowLongTermMemoryKey = booleanPreferencesKey("allow_long_term_memory")

    val preferences: Flow<MemoryPreferences> = context.memoryDataStore.data.map { prefs ->
        MemoryPreferences(
            persistConversation = prefs[persistConversationKey] ?: true,
            allowLongTermMemory = prefs[allowLongTermMemoryKey] ?: true
        )
    }

    suspend fun setPersistConversation(enabled: Boolean) {
        context.memoryDataStore.edit { it[persistConversationKey] = enabled }
    }

    suspend fun setAllowLongTermMemory(enabled: Boolean) {
        context.memoryDataStore.edit { it[allowLongTermMemoryKey] = enabled }
    }
}
