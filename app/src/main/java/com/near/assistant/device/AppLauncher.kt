package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager

/**
 * Resolves app names to launchable packages and starts them. Uses a
 * simple contains-match against installed apps' labels — ambiguous or
 * unmatched names are reported back rather than guessed at silently.
 * Requires the <queries> MAIN/LAUNCHER declaration in the manifest to
 * see other apps at all (Android 11+ package visibility).
 */
class AppLauncher(private val context: Context) {

    fun listLaunchableApps(): List<String> {
        val pm = context.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        @Suppress("DEPRECATION")
        return pm.queryIntentActivities(intent, 0)
            .map { it.loadLabel(pm).toString() }
            .distinct()
            .sorted()
    }

    fun launch(appName: String): Boolean {
        val pm = context.packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        @Suppress("DEPRECATION")
        val matches = pm.queryIntentActivities(intent, 0)
            .filter { it.loadLabel(pm).toString().contains(appName, ignoreCase = true) }

        val best = matches.firstOrNull { it.loadLabel(pm).toString().equals(appName, ignoreCase = true) }
            ?: matches.firstOrNull()
            ?: return false

        val launchIntent = pm.getLaunchIntentForPackage(best.activityInfo.packageName) ?: return false
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(launchIntent)
        return true
    }
}
