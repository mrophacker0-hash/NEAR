package com.near.assistant.device

import android.content.Context
import android.content.Intent
import android.net.Uri

class WebLauncher(private val context: Context) {

    fun openUrl(url: String): Boolean {
        val normalized = if (url.startsWith("http://") || url.startsWith("https://")) {
            url
        } else {
            "https://$url"
        }
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(normalized)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    fun search(query: String): Boolean {
        return openUrl("https://www.google.com/search?q=" + Uri.encode(query))
    }
}
