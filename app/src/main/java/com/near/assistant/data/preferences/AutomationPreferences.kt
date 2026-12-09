package com.near.assistant.data.preferences

import android.content.Context

/**
 * Deliberately plain SharedPreferences rather than DataStore, unlike
 * every other preference in this app: this flag is read directly from
 * the Action Engine, and a single synchronous boolean read is a
 * reasonable, deliberate exception to the DataStore pattern used
 * elsewhere for reactive, UI-bound settings.
 */
class AutomationPreferences(context: Context) {
    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun isEnabled(): Boolean = prefs.getBoolean(KEY_ENABLED, false)

    fun setEnabled(enabled: Boolean) {
        prefs.edit().putBoolean(KEY_ENABLED, enabled).apply()
    }

    companion object {
        private const val PREFS_NAME = "near_automation_prefs"
        private const val KEY_ENABLED = "automation_enabled"
    }
}
