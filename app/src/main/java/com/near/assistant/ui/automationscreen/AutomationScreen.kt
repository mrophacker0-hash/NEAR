package com.near.assistant.ui.automationscreen

import android.content.Intent
import android.provider.Settings
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import java.text.DateFormat
import java.util.Date

@Composable
fun AutomationScreen(
    viewModel: AutomationViewModel = viewModel()
) {
    val context = LocalContext.current
    val automationEnabled by viewModel.automationEnabled.collectAsState()
    val recentLog by viewModel.recentLog.collectAsState()
    var serviceConnected by remember { mutableStateOf(viewModel.isServiceConnected()) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Automation", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Lets NEAR read and tap things on your screen — e.g. \"open YouTube and " +
                "search for cat videos\". This doesn't work everywhere: secure screens, " +
                "banking apps, games, and apps with anti-automation protections can and " +
                "do block it. NEAR will tell you when something couldn't be reached rather " +
                "than pretending it worked.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp)
        )

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(text = "Allow automation")
                Text(
                    text = "Master switch — off by default. When off, NEAR refuses every automation action.",
                    style = MaterialTheme.typography.bodyMedium
                )
            }
            Switch(checked = automationEnabled, onCheckedChange = viewModel::setAutomationEnabled)
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 16.dp))

        Text(text = "Accessibility Service", style = MaterialTheme.typography.titleMedium)
        Text(
            text = if (serviceConnected) "Connected" else "Not connected — enable it in system Settings",
            style = MaterialTheme.typography.bodyMedium,
            color = if (serviceConnected) {
                MaterialTheme.colorScheme.primary
            } else {
                MaterialTheme.colorScheme.error
            },
            modifier = Modifier.padding(top = 4.dp, bottom = 8.dp)
        )
        Row {
            Button(
                onClick = { context.startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)) },
                modifier = Modifier.padding(end = 8.dp)
            ) {
                Text("Open Accessibility Settings")
            }
            TextButton(onClick = { serviceConnected = viewModel.isServiceConnected() }) {
                Text("Refresh")
            }
        }

        HorizontalDivider(modifier = Modifier.padding(vertical = 16.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Text(text = "Recent action history", style = MaterialTheme.typography.titleMedium)
            TextButton(onClick = viewModel::clearLog) { Text("Clear") }
        }

        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = 8.dp)
        ) {
            items(recentLog) { entry ->
                val time = DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(entry.timestamp))
                Text(
                    text = "$time — ${entry.description} — ${if (entry.success) "OK" else "Failed"}",
                    color = if (entry.success) {
                        MaterialTheme.colorScheme.onSurface
                    } else {
                        MaterialTheme.colorScheme.error
                    },
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.padding(vertical = 4.dp)
                )
                HorizontalDivider()
            }
        }
    }
}
