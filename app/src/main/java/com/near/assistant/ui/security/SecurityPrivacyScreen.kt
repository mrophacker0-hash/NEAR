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
    val memoryPreferences by viewModel.memoryPreferences.collectAsState()
    val securityPreferences by viewModel.securityPreferences.collectAsState()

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
                "in a local database on this device, protected by Android's normal " +
                "per-app sandboxing — nothing is uploaded, synced, or backed up to " +
                "any server by NEAR itself. Your messages are sent to Google's " +
                "Gemini API (via Firebase AI Logic) to generate replies, governed by " +
                "Google's own data handling. NEAR does not automatically scan your " +
                "messages for passwords, tokens, or other secrets and never stores " +
                "them automatically — long-term memory only ever contains what you " +
                "manually type into the Memory screen. Because nothing genuinely " +
                "secret is stored, there's no separate encryption layer on top of " +
                "Android's own app sandbox right now — that's the right place to add " +
                "one if that ever changes.",
            style = MaterialTheme.typography.bodyMedium
        )

        Text(
            text = "Confirming sensitive actions",
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )
        Text(
            text = "Calling someone and clearing stored data both require your " +
                "explicit confirmation first. When the toggle below is on, that " +
                "confirmation includes your phone's biometric or screen-lock prompt " +
                "— real Android authentication, not anything NEAR invents itself. " +
                "Once you've authenticated, further sensitive actions within about 5 " +
                "minutes won't re-prompt. If your device has no biometric or screen " +
                "lock set up at all, NEAR skips this step rather than blocking you " +
                "out of a feature you have no way to unlock.",
            style = MaterialTheme.typography.bodyMedium
        )

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 16.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Require biometric confirmation for sensitive actions")
            }
            Switch(
                checked = securityPreferences.requireBiometricForSensitiveActions,
                onCheckedChange = viewModel::setRequireBiometric
            )
        }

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
                checked = memoryPreferences.persistConversation,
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
                checked = memoryPreferences.allowLongTermMemory,
                onCheckedChange = viewModel::setAllowLongTermMemory
            )
        }
    }
}
