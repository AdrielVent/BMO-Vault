package com.goldengoalsoccer.bmovault.ui.screens

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.goldengoalsoccer.bmovault.ui.components.BMOCard
import com.goldengoalsoccer.bmovault.ui.theme.LocalBMOTheme

@Composable
fun CartridgesScreen(
    contentPadding: PaddingValues,
    modifier: Modifier = Modifier,
) {
    val tokens = LocalBMOTheme.current

    Column(
        modifier = modifier
            .fillMaxSize()
            .padding(contentPadding)
            .padding(20.dp),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Text(
            text = "Cartridges",
            style = MaterialTheme.typography.headlineMedium,
            fontWeight = FontWeight.Bold,
            color = tokens.textPrimary,
        )
        BMOCard {
            Text(
                text = "Curated offline playlists will appear here. Port your iOS cartridge store to sync saved shelves.",
                color = tokens.textSecondary,
            )
        }
    }
}
