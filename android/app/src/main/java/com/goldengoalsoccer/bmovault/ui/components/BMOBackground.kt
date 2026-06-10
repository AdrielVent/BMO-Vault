package com.goldengoalsoccer.bmovault.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.goldengoalsoccer.bmovault.ui.theme.AeroMeshBackground
import com.goldengoalsoccer.bmovault.ui.theme.BMOThemeMode
import com.goldengoalsoccer.bmovault.ui.theme.LocalBMOTheme

@Composable
fun BMOBackground(
    themeMode: BMOThemeMode,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    val tokens = LocalBMOTheme.current
    Box(
        modifier = modifier
            .fillMaxSize()
            .background(tokens.canvas),
    ) {
        if (themeMode == BMOThemeMode.AERO) {
            AeroMeshBackground(Modifier.fillMaxSize())
        }
        content()
    }
}
