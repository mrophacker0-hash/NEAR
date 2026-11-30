package com.near.assistant.ui.about

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.near.assistant.BuildConfig
import com.near.assistant.security.DebugAppCheckTokenReader

@Composable
fun AboutScreen() {
    val context = LocalContext.current
    var debugToken by remember { mutableStateOf<String?>(null) }

    if (BuildConfig.DEBUG) {
        LaunchedEffect(Unit) {
            debugToken = DebugAppCheckTokenReader.readDebugSecretFromLogcat()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        verticalArrangement = Arrangement.Center,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(text = "About NEAR", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Milestone 2: Gemini integration & personality.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp)
        )

        if (BuildConfig.DEBUG) {
            Text(
                text = "App Check debug token (debug builds only):",
                style = MaterialTheme.typography.labelLarge,
                modifier = Modifier.padding(top = 24.dp)
            )
            Text(
                text = debugToken
                    ?: "Not found yet — send a chat message first (that's what triggers Firebase to generate and log it), then reopen this screen.",
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(top = 4.dp)
            )
            if (debugToken != null) {
                Button(
                    onClick = { copyDebugTokenToClipboard(context, debugToken!!) },
                    modifier = Modifier.padding(top = 12.dp)
                ) {
                    Text("Copy token")
                }
            }
        }
    }
}

private fun copyDebugTokenToClipboard(context: Context, text: String) {
    val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    clipboard.setPrimaryClip(ClipData.newPlainText("App Check debug token", text))
}
