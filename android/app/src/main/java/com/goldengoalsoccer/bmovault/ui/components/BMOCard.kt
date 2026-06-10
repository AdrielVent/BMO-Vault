package com.goldengoalsoccer.bmovault.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.goldengoalsoccer.bmovault.ui.theme.LocalBMOTheme

@Composable
fun BMOCard(
    modifier: Modifier = Modifier,
    padding: Dp = 16.dp,
    content: @Composable () -> Unit,
) {
    val tokens = LocalBMOTheme.current
    val shape = RoundedCornerShape(tokens.cardCornerRadius.dp)

    val surfaceModifier = if (tokens.cardShadowElevation > 0f) {
        modifier.shadow(
            elevation = tokens.cardShadowElevation.dp,
            shape = shape,
            ambientColor = Color.Black.copy(alpha = 0.4f),
            spotColor = Color.Black.copy(alpha = 0.4f),
        )
    } else {
        modifier
    }

    Surface(
        modifier = surfaceModifier,
        shape = shape,
        color = if (tokens.useGlassCard) {
            Color.White.copy(alpha = 0.28f)
        } else {
            tokens.cardSurface
        },
        border = BorderStroke(tokens.cardBorderWidth.dp, tokens.cardBorderColor),
    ) {
        Box(
            modifier = if (tokens.useGlassCard) {
                Modifier.background(
                    brush = androidx.compose.ui.graphics.Brush.verticalGradient(
                        colors = listOf(
                            Color.White.copy(alpha = 0.35f),
                            Color.White.copy(alpha = 0.08f),
                        ),
                    ),
                )
            } else {
                Modifier
            },
        ) {
            Box(Modifier.padding(padding)) {
                content()
            }
        }
    }
}
