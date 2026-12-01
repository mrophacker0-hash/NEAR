package com.near.assistant.security

import android.util.Log
import java.io.BufferedReader
import java.io.InputStreamReader

/**
 * Debug-only helper: reads this app's own recent logcat output to surface
 * the Firebase App Check debug secret. Returns a human-readable result
 * either way — including diagnostic text when logcat access itself seems
 * blocked — rather than a bare null, since on some OEM Android builds
 * even an app's own logcat reads are restricted.
 */
object DebugAppCheckTokenReader {

    fun readDebugSecretFromLogcat(): String? {
        return try {
            val process = Runtime.getRuntime().exec(arrayOf("logcat", "-d"))
            val output = BufferedReader(InputStreamReader(process.inputStream)).readText()
            val marker = "Enter this debug secret into the allow list"
            val matchedLine = output.lineSequence().firstOrNull { it.contains(marker) }

            when {
                matchedLine != null -> matchedLine.substringAfterLast(':').trim()
                output.isBlank() -> "DIAG: logcat returned nothing at all — this device likely blocks even an app's own logcat reads."
                else -> "DIAG: logcat returned ${output.lines().size} lines, but none mentioned the debug secret. Try sending another chat message, then reopen this screen."
            }
        } catch (e: Exception) {
            Log.w("NEAR", "Could not read App Check debug secret from logcat", e)
            "DIAG: logcat command failed (${e.message})."
        }
    }
}
