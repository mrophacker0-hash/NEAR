package com.near.assistant.security

import android.content.Context
import java.io.File

/**
 * Debug-only helper: reads the Firebase App Check debug secret directly
 * from the app's own private storage, instead of parsing logcat. The
 * debug provider persists this UUID to SharedPreferences the first time
 * it's created (file name prefixed
 * "com.google.firebase.appcheck.debug.store.", key
 * "com.google.firebase.appcheck.debug.DEBUG_SECRET") — reading an app's
 * own SharedPreferences needs no permission and isn't subject to the
 * OEM logcat restrictions some devices impose, which is why this
 * replaces the earlier logcat-based approach.
 */
object DebugAppCheckTokenReader {

    private const val KEY = "com.google.firebase.appcheck.debug.DEBUG_SECRET"
    private const val PREFS_PREFIX = "com.google.firebase.appcheck.debug.store."

    fun readDebugSecret(context: Context): String? {
        val prefsDir = File(context.applicationInfo.dataDir, "shared_prefs")
        val matchingFile = prefsDir.listFiles { file -> file.name.startsWith(PREFS_PREFIX) }
            ?.firstOrNull()
            ?: return null

        val prefsName = matchingFile.name.removeSuffix(".xml")
        val prefs = context.getSharedPreferences(prefsName, Context.MODE_PRIVATE)
        return prefs.getString(KEY, null)
    }
}
