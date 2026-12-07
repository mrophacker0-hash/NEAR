package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.provider.AlarmClock

/**
 * Opens the Clock app's own alarm-creation screen pre-filled — this
 * shows the system UI for the user to confirm rather than silently
 * creating the alarm, which needs no special permission.
 */
class AlarmLauncher(private val context: Context) {

    fun createAlarm(hour: Int, minute: Int, label: String?): Boolean {
        return try {
            val intent = Intent(AlarmClock.ACTION_SET_ALARM).apply {
                putExtra(AlarmClock.EXTRA_HOUR, hour)
                putExtra(AlarmClock.EXTRA_MINUTES, minute)
                if (!label.isNullOrBlank()) putExtra(AlarmClock.EXTRA_MESSAGE, label)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
