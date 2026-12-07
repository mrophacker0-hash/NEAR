package com.near.assistant.ui.devicecontrol

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun DeviceControlScreen(
    viewModel: DeviceControlViewModel = viewModel()
) {
    val apps by viewModel.apps.collectAsState()
    val isLoading by viewModel.isLoading.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "Device Control", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "NEAR can also do these from Chat — try \"open Chrome\" or " +
                "\"open Wi-Fi settings\". This screen is a manual fallback.",
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.padding(top = 8.dp, bottom = 16.dp)
        )

        Text(text = "Quick settings", style = MaterialTheme.typography.titleMedium)
        Row(modifier = Modifier.fillMaxWidth().padding(top = 8.dp)) {
            OutlinedButton(
                onClick = { viewModel.openSettings("wifi") },
                modifier = Modifier.padding(end = 8.dp)
            ) { Text("Wi-Fi") }
            OutlinedButton(
                onClick = { viewModel.openSettings("bluetooth") },
                modifier = Modifier.padding(end = 8.dp)
            ) { Text("Bluetooth") }
        }
        Row(modifier = Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 16.dp)) {
            OutlinedButton(
                onClick = { viewModel.openSettings("display") },
                modifier = Modifier.padding(end = 8.dp)
            ) { Text("Display") }
            OutlinedButton(
                onClick = { viewModel.openSettings("sound") },
                modifier = Modifier.padding(end = 8.dp)
            ) { Text("Sound") }
            OutlinedButton(onClick = { viewModel.openSettings("battery") }) { Text("Battery") }
        }

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Text(text = "Installed apps", style = MaterialTheme.typography.titleMedium)
            TextButton(onClick = viewModel::refreshApps) { Text("Refresh") }
        }

        if (isLoading) {
            CircularProgressIndicator(modifier = Modifier.padding(top = 16.dp))
        }

        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .padding(top = 8.dp)
        ) {
            items(apps) { appName ->
                Button(
                    onClick = { viewModel.launchApp(appName) },
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 2.dp)
                ) {
                    Text(appName, modifier = Modifier.fillMaxWidth())
                }
                HorizontalDivider()
            }
        }
    }
}
