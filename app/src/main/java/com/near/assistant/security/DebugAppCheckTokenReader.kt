package com.near.assistant.security

import android.util.Log
import java.io.BufferedReader
import java.io.InputStreamReader

/**
 * Debug-only helper: reads this app's own recent logcat output to surface
 * the Firebase App Check debug secret that DebugAppCheckProviderFactory
 * logs on first use. Android normally expects you to read this from
 * Android Studio's Logcat pane; since this project is built without
 * Android Studio, we read our own process's log lines instead — apps are
 * generally permitted to read logcat entries tagged under their own UID
 * without any special permission.
 *
 * If this comes back null on your device (some OEM Android builds
 * restrict even own-process logcat reads), the fallback is enabling
 * Developer Options > Wireless debugging, pairing `adb` from any
 * computer, and running `adb logcat -s DebugAppCheckProvider:D` there.
 */
object DebugAppCheckTokenReader {

    fun readDebugSecretFromLogcat(): String? {
        return try {
            val process = Runtime.getRuntime()
                .exec(arrayOf("logcat", "-d", "-s", "DebugAppCheckProvider:D"))
            val output = BufferedReader(InputStreamReader(process.inputStream)).readText()
            val marker = "Enter this debug secret into the allow list"
            output.lineSequence()
                .firstOrNull { it.contains(marker) }
                ?.substringAfterLast(':')
                ?.trim()
        } catch (e: Exception) {
            Log.w("NEAR", "Could not read App Check debug secret from logcat", e)
            null
        }
    }
}
