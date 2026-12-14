package com.example.unifiedreader.ui.components

import android.animation.ValueAnimator
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.layout.onVisibilityChanged
import androidx.compose.ui.platform.LocalWindowInfo
import com.example.unifiedreader.ui.theme.AppCoverColors
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Only the soft pool behind the jacket moves. Its translation invalidates drawing, never layout. */
@Composable
fun LoopAmbientField(cover: AppCoverColors?, modifier: Modifier = Modifier, active: Boolean = true) {
    val colors = LocalLoopColors.current
    val base = cover?.tintStart ?: colors.raised
    val end = cover?.tintEnd ?: colors.raised
    val accent = cover?.accent ?: colors.action
    var visible by remember { mutableStateOf(false) }
    val focused = LocalWindowInfo.current.isWindowFocused
    val allowMotion = !colors.highContrast && ValueAnimator.areAnimatorsEnabled()
    val foreground = visible && active && focused
    val drift = if (foreground && allowMotion) {
        rememberInfiniteTransition(label = "Reading light").animateFloat(
            initialValue = 0f, targetValue = 1f,
            animationSpec = infiniteRepeatable(tween(11000, easing = FastOutSlowInEasing), RepeatMode.Reverse),
            label = "Light position",
        )
    } else null
    Box(
        modifier.onVisibilityChanged(minFractionVisible = 0.1f) { visible = it }.drawWithCache {
            val ground = Brush.linearGradient(listOf(base, end))
            val light = Brush.radialGradient(
                listOf(accent.copy(alpha = 0.29f), accent.copy(alpha = 0f)),
                center = Offset(size.width * 0.94f, size.height * 0.20f),
                radius = size.width * 0.78f,
            )
            onDrawBehind {
                drawRect(ground)
                if (!colors.highContrast) {
                    val phase = drift?.value ?: 0f
                    translate(-size.width * 0.24f * phase, size.height * 0.48f * phase) {
                        drawRect(light, topLeft = Offset(-size.width, -size.height), size = size * 3f)
                    }
                }
            }
        },
    )
}
