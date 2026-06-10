package com.goldengoalsoccer.bmovault.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.LibraryMusic
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Storage
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.goldengoalsoccer.bmovault.navigation.BMOTab
import com.goldengoalsoccer.bmovault.playback.PlaybackUiState
import com.goldengoalsoccer.bmovault.ui.theme.LocalBMOTheme

@Composable
fun BMOCommandDock(
    selectedTab: BMOTab,
    playbackState: PlaybackUiState,
    onTabSelected: (BMOTab) -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = LocalBMOTheme.current
    val capsuleShape = RoundedCornerShape(28.dp)

    Box(
        modifier = modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(horizontal = 20.dp, vertical = 12.dp),
        contentAlignment = Alignment.Center,
    ) {
        Row(
            modifier = Modifier
                .clip(capsuleShape)
                .background(Color.White.copy(alpha = 0.12f))
                .border(1.dp, Color.White.copy(alpha = 0.35f), capsuleShape)
                .padding(horizontal = 8.dp, vertical = 6.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (playbackState.isActive) {
                Text(
                    text = playbackState.title,
                    style = MaterialTheme.typography.labelMedium,
                    color = tokens.textPrimary,
                    fontWeight = FontWeight.SemiBold,
                    modifier = Modifier
                        .weight(1f)
                        .padding(horizontal = 12.dp),
                    maxLines = 1,
                )
            }

            DockTab(
                tab = BMOTab.Library,
                selected = selectedTab == BMOTab.Library,
                icon = { Icon(Icons.Default.LibraryMusic, contentDescription = "Library") },
                onClick = { onTabSelected(BMOTab.Library) },
            )
            DockTab(
                tab = BMOTab.Cartridges,
                selected = selectedTab == BMOTab.Cartridges,
                icon = { Icon(Icons.Default.Storage, contentDescription = "Cartridges") },
                onClick = { onTabSelected(BMOTab.Cartridges) },
            )
            DockTab(
                tab = BMOTab.Settings,
                selected = selectedTab == BMOTab.Settings,
                icon = { Icon(Icons.Default.Settings, contentDescription = "Settings") },
                onClick = { onTabSelected(BMOTab.Settings) },
            )
        }
    }
}

@Composable
private fun DockTab(
    tab: BMOTab,
    selected: Boolean,
    icon: @Composable () -> Unit,
    onClick: () -> Unit,
) {
    val tokens = LocalBMOTheme.current
    val bg = if (selected) tokens.surfaceTeal.copy(alpha = 0.35f) else Color.Transparent

    IconButton(
        onClick = onClick,
        modifier = Modifier
            .clip(RoundedCornerShape(20.dp))
            .background(bg),
    ) {
        icon()
    }
}
