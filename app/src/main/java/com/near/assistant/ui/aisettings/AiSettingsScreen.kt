package com.near.assistant.ui.aisettings

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import com.near.assistant.core.LanguagePreference

@Composable
fun AiSettingsScreen(
    viewModel: AiSettingsViewModel = viewModel()
) {
    val currentPreference by viewModel.languagePreference.collectAsState()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp)
    ) {
        Text(text = "AI Settings", style = MaterialTheme.typography.titleLarge)
        Text(
            text = "Reply language",
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(top = 24.dp, bottom = 8.dp)
        )
        LanguagePreference.entries.forEach { preference ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .selectable(
                        selected = currentPreference == preference,
                        onClick = { viewModel.setLanguagePreference(preference) }
                    )
                    .padding(vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                RadioButton(
                    selected = currentPreference == preference,
                    onClick = { viewModel.setLanguagePreference(preference) }
                )
                Text(text = preference.label, modifier = Modifier.padding(start = 8.dp))
            }
        }
    }
}
