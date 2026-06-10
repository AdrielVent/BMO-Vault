package com.goldengoalsoccer.bmovault.ui.theme

/**
 * Mirrors iOS [BMOThemeMode] — three visual architectures for BMO Vault.
 */
enum class BMOThemeMode(val storageKey: String, val label: String) {
    CLASSIC("Classic BMO", "Classic BMO"),
    DARK_VOID("Dark Void", "Dark Void"),
    AERO("BMO Aero", "BMO Aero ✨");

    companion object {
        fun from(raw: String?): BMOThemeMode =
            entries.firstOrNull { it.storageKey == raw } ?: CLASSIC
    }
}

/**
 * Per-theme design tokens matching iOS Color+Theme.swift.
 */
data class BMOThemeTokens(
    val canvas: androidx.compose.ui.graphics.Color,
    val cardSurface: androidx.compose.ui.graphics.Color,
    val surfaceTeal: androidx.compose.ui.graphics.Color,
    val accentYellow: androidx.compose.ui.graphics.Color,
    val indicator: androidx.compose.ui.graphics.Color,
    val textPrimary: androidx.compose.ui.graphics.Color,
    val textSecondary: androidx.compose.ui.graphics.Color,
    val isLightScheme: Boolean,
    val cardCornerRadius: Float,
    val cardBorderWidth: Float,
    val cardBorderColor: androidx.compose.ui.graphics.Color,
    val cardShadowElevation: Float,
    val useGlassCard: Boolean,
)

fun tokensFor(mode: BMOThemeMode): BMOThemeTokens = when (mode) {
    BMOThemeMode.CLASSIC -> BMOThemeTokens(
        canvas = BMOColors.ForestCanvas,
        cardSurface = BMOColors.MintPanel,
        surfaceTeal = BMOColors.ClassicTeal,
        accentYellow = BMOColors.RetroYellow,
        indicator = BMOColors.RetroYellow,
        textPrimary = BMOColors.Cream,
        textSecondary = BMOColors.Cream.copy(alpha = 0.72f),
        isLightScheme = false,
        cardCornerRadius = 10f,
        cardBorderWidth = 2f,
        cardBorderColor = androidx.compose.ui.graphics.Color.Black.copy(alpha = 0.45f),
        cardShadowElevation = 0f,
        useGlassCard = false,
    )
    BMOThemeMode.DARK_VOID -> BMOThemeTokens(
        canvas = BMOColors.ObsidianCanvas,
        cardSurface = BMOColors.CharcoalSurface,
        surfaceTeal = BMOColors.VoidGray,
        accentYellow = androidx.compose.ui.graphics.Color.White,
        indicator = BMOColors.NeonGreen,
        textPrimary = androidx.compose.ui.graphics.Color.White,
        textSecondary = androidx.compose.ui.graphics.Color.White.copy(alpha = 0.55f),
        isLightScheme = false,
        cardCornerRadius = 16f,
        cardBorderWidth = 1f,
        cardBorderColor = androidx.compose.ui.graphics.Color.White.copy(alpha = 0.07f),
        cardShadowElevation = 8f,
        useGlassCard = false,
    )
    BMOThemeMode.AERO -> BMOThemeTokens(
        canvas = BMOColors.AeroBase,
        cardSurface = androidx.compose.ui.graphics.Color.White.copy(alpha = 0.30f),
        surfaceTeal = BMOColors.AeroBlue,
        accentYellow = BMOColors.AeroCyan,
        indicator = BMOColors.PoolAqua,
        textPrimary = BMOColors.AeroNavy,
        textSecondary = BMOColors.AeroNavy.copy(alpha = 0.75f),
        isLightScheme = true,
        cardCornerRadius = 16f,
        cardBorderWidth = 1.2f,
        cardBorderColor = androidx.compose.ui.graphics.Color.White.copy(alpha = 0.65f),
        cardShadowElevation = 0f,
        useGlassCard = true,
    )
}
