package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.net.Uri

/**
 * Opens the system dialer pre-filled with a number — the ONLY calling
 * mechanism NEAR has. ACTION_DIAL needs no dangerous permission and
 * still requires the user to tap Call themselves in the dialer, which is
 * a second, OS-level confirmation layer on top of NEAR's own in-app
 * confirmation dialog.
 */
class CallLauncher(private val context: Context) {
    fun dial(phoneNumber: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$phoneNumber")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }
}
