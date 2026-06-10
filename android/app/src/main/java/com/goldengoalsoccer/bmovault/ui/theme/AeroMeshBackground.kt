package com.goldengoalsoccer.bmovault.ui.theme

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import kotlin.math.cos
import kotlin.math.sin

/**
 * Animated Frutiger Aero mesh — mirrors iOS AeroMeshBackground (12s loop).
 */
@Composable
fun AeroMeshBackground(modifier: Modifier = Modifier) {
    val transition = rememberInfiniteTransition(label = "aero_mesh")
    val phase by transition.animateFloat(
        initialValue = 0f,
        targetValue = (Math.PI * 2).toFloat(),
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 12_000, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "aero_phase",
    )

    Canvas(modifier = modifier.fillMaxSize()) {
        val w = size.width
        val h = size.height
        val palette = listOf(
            BMOColors.PoolAqua,
            BMOColors.CrispLime,
            BMOColors.SkyBlue,
            BMOColors.SolarYellow,
            BMOColors.CloudWhite,
        )

        for (row in 0..2) {
            for (col in 0..2) {
                val idx = row * 3 + col
                val baseX = w * (col + 0.5f) / 3f
                val baseY = h * (row + 0.5f) / 3f
                val driftX = sin(phase + idx * 0.9f) * w * 0.08f
                val driftY = cos(phase + idx * 1.1f) * h * 0.08f
                val center = Offset(baseX + driftX, baseY + driftY)
                val radius = minOf(w, h) * 0.55f
                val color = palette[idx % palette.size]

                drawCircle(
                    brush = Brush.radialGradient(
                        colors = listOf(color.copy(alpha = 0.85f), Color.Transparent),
                        center = center,
                        radius = radius,
                    ),
                    radius = radius,
                    center = center,
                )
            }
        }

        drawRect(
            brush = Brush.linearGradient(
                colors = listOf(
                    BMOColors.AeroBase.copy(alpha = 0.35f),
                    Color.Transparent,
                    BMOColors.AeroCyan.copy(alpha = 0.2f),
                ),
                start = Offset(0f, 0f),
                end = Offset(w, h * (0.5f + 0.3f * sin(phase))),
            ),
        )
    }
}
