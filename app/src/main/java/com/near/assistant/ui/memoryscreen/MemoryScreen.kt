package com.near.assistant.ui.memoryscreen

import android.content.Intent
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.near.assistant.security.AuthSession
import com.near.assistant.ui.components.rememberBiometricAuthLauncher
import kotlinx.coroutines.delay

@Composable
fun MemoryScreen(
    viewModel: MemoryViewModel = viewModel()
) {
    val facts by viewModel.facts.collectAsState()
    val memoryPreferences by viewModel.memoryPreferences.collectAsState()
    val securityPreferences by viewModel.securityPreferences.collectAsState()
    val statusMessage by viewModel.statusMessage.collectAsState()
    val exportedFileUri by viewModel.exportedFileUri.collectAsState()
    val context = LocalContext.current
    val biometricAuth = rememberBiometricAuthLauncher()

    var newFactText by remember { mutableStateOf("") }
    var showClearFactsConfirm by remember { mutableStateOf(false) }
    var showClearConversationConfirm by remember { mutableStateOf(false) }

    fun runSecurely(action: () -> Unit) {
        if (securityPreferences.requireBiometricForSensitiveActions && !AuthSession.isRecentlyAuthenticated()) {
            biometricAuth(
                "Confirm",
                "Authenticate to continue",
                {
                    AuthSession.markAuthenticated()
                    action()
                },
                { /* authentication failed or cancelled — do nothing further */ }
            )
        } else {
            action()
        }
    }

    val importLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri ->
        uri?.let { viewModel.importData(it) }
    }

    LaunchedEffect(exportedFileUri) {
        exportedFileUri?.let { uri ->
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "application/json"
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            context.startActivity(Intent.createChooser(intent, "Export NEAR data"))
            viewModel.onExportShared()
        }
    }

    LaunchedEffect(statusMessage) {
        if (statusMessage != null) {
            delay(4000)
            viewModel.clearStatusMessage()
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Memory", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Everything here lives only in this app's local database on your " +
                "device — nothing is uploaded or synced anywhere. NEAR never " +
                "automatically stores passwords, tokens, or other secrets; the facts " +
                "below are only ever added when you type them in yourself.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp)
        )

        statusMessage?.let { message ->
            Text(
                text = message,
                color = MaterialTheme.colorScheme.primary,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.padding(bottom = 8.dp)
            )
        }

        Text(text = "Long-term memory", style = MaterialTheme.typography.titleMedium)

        if (!memoryPreferences.allowLongTermMemory) {
            Text(
                text = "Long-term memory is turned off (Security & Privacy). You can " +
                    "still remove what's already stored below.",
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.error,
                modifier = Modifier.padding(vertical = 8.dp)
            )
        } else {
            Row(modifier = Modifier.fillMaxWidth().padding(top = 8.dp)) {
                OutlinedTextField(
                    value = newFactText,
                    onValueChange = { newFactText = it },
                    modifier = Modifier.weight(1f),
                    placeholder = { Text("Add something for NEAR to remember") },
                    singleLine = true
                )
                Button(
                    onClick = {
                        viewModel.addFact(newFactText)
                        newFactText = ""
                    },
                    modifier = Modifier.padding(start = 8.dp)
                ) {
                    Text("Add")
                }
            }
        }

        LazyColumn(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(top = 8.dp)
        ) {
            items(facts) { fact ->
                Row(modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                    Text(text = fact.content, modifier = Modifier.weight(1f))
                    IconButton(onClick = { viewModel.deleteFact(fact.id) }) {
                        Icon(Icons.Default.Delete, contentDescription = "Delete")
                    }
                }
                HorizontalDivider()
            }
        }

        if (facts.isNotEmpty()) {
            TextButton(onClick = { showClearFactsConfirm = true }) {
                Text("Clear all long-term memory")
            }
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))

        Text(text = "Conversation history", style = MaterialTheme.typography.titleMedium)
        TextButton(onClick = { showClearConversationConfirm = true }) {
            Text("Clear conversation history")
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 8.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            OutlinedButton(onClick = { viewModel.exportData() }) {
                Text("Export data")
            }
            OutlinedButton(onClick = { importLauncher.launch(arrayOf("application/json", "*/*")) }) {
                Text("Import data")
            }
        }
    }

    if (showClearFactsConfirm) {
        AlertDialog(
            onDismissRequest = { showClearFactsConfirm = false },
            title = { Text("Clear all long-term memory?") },
            text = { Text("This permanently deletes everything NEAR remembers long-term. This can't be undone.") },
            confirmButton = {
                TextButton(onClick = {
                    showClearFactsConfirm = false
                    runSecurely { viewModel.clearAllFacts() }
                }) { Text("Clear") }
            },
            dismissButton = {
                TextButton(onClick = { showClearFactsConfirm = false }) { Text("Cancel") }
            }
        )
    }

    if (showClearConversationConfirm) {
        AlertDialog(
            onDismissRequest = { showClearConversationConfirm = false },
            title = { Text("Clear conversation history?") },
            text = { Text("This permanently deletes NEAR's saved chat history. This can't be undone.") },
            confirmButton = {
                TextButton(onClick = {
                    showClearConversationConfirm = false
                    runSecurely { viewModel.clearConversationHistory() }
                }) { Text("Clear") }
            },
            dismissButton = {
                TextButton(onClick = { showClearConversationConfirm = false }) { Text("Cancel") }
            }
        )
    }
}
