package com.near.assistant.ui.voicesettings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.weight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Slider
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun VoiceSettingsScreen(
    viewModel: VoiceSettingsViewModel = viewModel()
) {
    val settings by viewModel.voiceSettings.collectAsState()
    val availableVoices by viewModel.availableVoices.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(24.dp)
    ) {
        Text(text = "Voice Settings", style = MaterialTheme.typography.titleLarge)

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 24.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(text = "Speak NEAR's replies aloud")
            Switch(checked = settings.autoSpeak, onCheckedChange = viewModel::setAutoSpeak)
        }

        Text(
            text = "Speech rate: ${"%.1f".format(settings.speechRate)}x",
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(top = 24.dp)
        )
        Slider(
            value = settings.speechRate,
            onValueChange = viewModel::setSpeechRate,
            valueRange = 0.5f..2.0f
        )

        Text(
            text = "Pitch: ${"%.1f".format(settings.pitch)}",
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(top = 16.dp)
        )
        Slider(
            value = settings.pitch,
            onValueChange = viewModel::setPitch,
            valueRange = 0.5f..2.0f
        )

        Text(
            text = "Voice — tap Test to preview before picking",
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .selectable(
                    selected = settings.voiceName == null,
                    onClick = { viewModel.setVoiceName(null) }
                )
                .padding(vertical = 4.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            RadioButton(selected = settings.voiceName == null, onClick = { viewModel.setVoiceName(null) })
            Text(text = "Default", modifier = Modifier.weight(1f).padding(start = 8.dp))
            TextButton(onClick = { viewModel.previewVoice(null) }) {
                Text("Test")
            }
        }

        availableVoices.forEach { voice ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .selectable(
                        selected = settings.voiceName == voice.name,
                        onClick = { viewModel.setVoiceName(voice.name) }
                    )
                    .padding(vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                RadioButton(
                    selected = settings.voiceName == voice.name,
                    onClick = { viewModel.setVoiceName(voice.name) }
                )
                Text(text = voice.name, modifier = Modifier.weight(1f).padding(start = 8.dp))
                TextButton(onClick = { viewModel.previewVoice(voice.name) }) {
                    Text("Test")
                }
            }
        }
    }
}
