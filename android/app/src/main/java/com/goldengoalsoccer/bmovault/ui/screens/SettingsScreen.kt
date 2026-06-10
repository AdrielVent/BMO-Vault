package com.goldengoalsoccer.bmovault.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.goldengoalsoccer.bmovault.ui.components.BMOCard
import com.goldengoalsoccer.bmovault.ui.theme.BMOThemeMode
import com.goldengoalsoccer.bmovault.ui.theme.LocalBMOTheme
import com.goldengoalsoccer.bmovault.viewmodel.SettingsUiState

@Composable
fun SettingsScreen(
    state: SettingsUiState,
    onThemeSelected: (BMOThemeMode) -> Unit,
    onApiKeyChange: (String) -> Unit,
    onSaveApiKey: () -> Unit,
    onClearApiKey: () -> Unit,
    contentPadding: PaddingValues,
    modifier: Modifier = Modifier,
) {
    val tokens = LocalBMOTheme.current

    Column(
        modifier = modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(contentPadding)
            .padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Text(
            text = "Settings",
            style = MaterialTheme.typography.headlineMedium,
            fontWeight = FontWeight.Bold,
            color = tokens.textPrimary,
        )

        BMOCard {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Theme", style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                BMOThemeMode.entries.forEach { mode ->
                    FilterChip(
                        selected = state.themeMode == mode,
                        onClick = { onThemeSelected(mode) },
                        label = { Text(mode.label) },
                    )
                }
            }
        }

        BMOCard {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(
                    "Bring Your Own Key",
                    style = MaterialTheme.typography.titleMedium,
                    color = tokens.textPrimary,
                )
                Text(
                    "Stored with EncryptedSharedPreferences (AES-256-GCM).",
                    color = tokens.textSecondary,
                )
                OutlinedTextField(
                    value = state.apiKeyDraft,
                    onValueChange = onApiKeyChange,
                    modifier = Modifier.fillMaxWidth(),
                    label = { Text("YOUTUBE_API_KEY") },
                    singleLine = true,
                )
                Button(onClick = onSaveApiKey, modifier = Modifier.fillMaxWidth()) {
                    Text("Save API Key")
                }
                Button(onClick = onClearApiKey, modifier = Modifier.fillMaxWidth()) {
                    Text("Clear API Key")
                }
                state.savedMessage?.let {
                    Text(it, color = tokens.indicator)
                }
            }
        }
    }
}
