package com.near.assistant.ui.security

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun SecurityPrivacyScreen(
    viewModel: SecurityPrivacyViewModel = viewModel()
) {
    val preferences by viewModel.memoryPreferences.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(24.dp)
    ) {
        Text(text = "Security & Privacy", style = MaterialTheme.typography.titleLarge)

        Text(
            text = "What NEAR stores and where",
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )
        Text(
            text = "Conversation history and long-term memory facts are stored only " +
                "in a local database on this device. Nothing is uploaded, synced, or " +
                "backed up to any server by NEAR itself. Your messages are sent to " +
                "Google's Gemini API (via Firebase AI Logic) to generate replies, " +
                "governed by Google's own data handling — but the stored history and " +
                "memory facts you see in the Memory screen live only here. NEAR does " +
                "not automatically scan your messages for passwords, tokens, or " +
                "other secrets and never stores them automatically — long-term " +
                "memory only ever contains what you manually type into the Memory " +
                "screen.",
            style = MaterialTheme.typography.bodyMedium
        )

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 24.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Save conversation history")
                Text(
                    text = "When off, chats still work this session but aren't saved for next time.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
            Switch(
                checked = preferences.persistConversation,
                onCheckedChange = viewModel::setPersistConversation
            )
        }

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Allow long-term memory")
                Text(
                    text = "When off, you can't add new facts in Memory, but existing ones stay until you delete them.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
            Switch(
                checked = preferences.allowLongTermMemory,
                onCheckedChange = viewModel::setAllowLongTermMemory
            )
        }
    }
}
