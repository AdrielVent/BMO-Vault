package com.goldengoalsoccer.bmovault.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

val LocalBMOTheme = staticCompositionLocalOf { tokensFor(BMOThemeMode.CLASSIC) }

@Composable
fun BMOVaultTheme(
    mode: BMOThemeMode,
    content: @Composable () -> Unit,
) {
    val tokens = tokensFor(mode)
    val colorScheme = if (tokens.isLightScheme) {
        lightColorScheme(
            primary = tokens.surfaceTeal,
            onPrimary = Color.White,
            secondary = tokens.accentYellow,
            background = tokens.canvas,
            onBackground = tokens.textPrimary,
            surface = tokens.cardSurface,
            onSurface = tokens.textPrimary,
        )
    } else {
        darkColorScheme(
            primary = tokens.surfaceTeal,
            onPrimary = Color.Black,
            secondary = tokens.accentYellow,
            background = tokens.canvas,
            onBackground = tokens.textPrimary,
            surface = tokens.cardSurface,
            onSurface = tokens.textPrimary,
        )
    }

    CompositionLocalProvider(LocalBMOTheme provides tokens) {
        MaterialTheme(
            colorScheme = colorScheme,
            content = content,
        )
    }
}
