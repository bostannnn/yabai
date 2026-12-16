package com.example.unifiedreader.ui.components

import android.animation.ValueAnimator
import androidx.compose.animation.core.LinearEasing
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
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.layout.onVisibilityChanged
import androidx.compose.ui.platform.LocalWindowInfo
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.Hsl
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.contrastRatio
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin

val LoopReadingInk = Color(0xFF13111C)

private const val MinimumChroma = 0.075f
private const val MinimumContrast = 5.5
private const val LightnessLimit = 0.96f
private const val LightnessStep = 0.025f
private const val SimilarHue = 10f
private const val SecondaryOffset = 18f
private const val ShadowOffset = 12f
private const val ReflectionOffset = 9f
private const val PaperThreshold = 0.5f
private val Silver = Hsl(205f, 0.10f, 0.81f)
private val Pewter = Silver.copy(l = 0.64f)
private val Ivory = Hsl(44f, 0.24f, 0.98f)
private val Steel = Hsl(208f, 0.13f, 0.56f)
private val WarmFoil = Hsl(37f, 0.34f, 0.80f)
private const val FoilSaturation = 0.68f
private const val MinimumSaturation = 0.45f
private const val MaximumSaturation = 0.94f
private const val GroundLight = 0.74f
private const val GlowLight = 0.95f
private const val ShadowLight = 0.59f
private const val ReflectionLight = 0.80f

private fun Hsl.muted() = s * (1f - abs(2f * l - 1f)) < MinimumChroma

private fun Hsl.readableTone(): Color {
    var color = this
    while (color.l < LightnessLimit && contrastRatio(color.toArgb(), LoopReadingInk.toArgb()) < MinimumContrast) {
        color = color.copy(l = color.l + LightnessStep)
    }
    return Color(color.toArgb())
}

internal fun readingLightTones(cover: AppCoverSwatches?, fallback: Color): List<Color> {
    val main = Hsl.of(cover?.ambient ?: fallback.toArgb())
    val second = Hsl.of(cover?.ambientSecond ?: fallback.toArgb())
    val accent = cover?.accent?.let(Hsl::of)
    if (main.muted() && second.muted()) {
        // Black jackets reflect silver and white ones reflect pewter. Preserve small foil accents.
        val ground = if (main.l < PaperThreshold) Silver else Pewter
        val foil = if (accent == null) WarmFoil else WarmFoil.copy(h = accent.h, s = FoilSaturation)
        return listOf(ground, Ivory, Steel, foil).map { it.readableTone() }
    }
    val base = if (main.muted()) second else main
    val other = if (!second.muted() && abs(second.h - base.h) > SimilarHue) second.h else accent?.h ?: base.h + SecondaryOffset
    val chroma = base.s.coerceIn(MinimumSaturation, MaximumSaturation)
    return listOf(
        Hsl(base.h, chroma, GroundLight), Hsl(other, chroma, GlowLight),
        Hsl(base.h - ShadowOffset, chroma, ShadowLight), Hsl(other + ReflectionOffset, chroma, ReflectionLight),
    ).map { it.readableTone() }
}

/** Cache the four shaders. Only their transforms change on each frame. */
@Composable
fun LoopAmbientField(cover: AppCoverSwatches?, modifier: Modifier = Modifier, active: Boolean = true) {
    val colors = LocalLoopColors.current
    val tones = remember(cover, colors.action) { readingLightTones(cover, colors.action) }
    var visible by remember { mutableStateOf(false) }
    val focused = LocalWindowInfo.current.isWindowFocused
    val allowMotion = !colors.highContrast && ValueAnimator.areAnimatorsEnabled()
    val foreground = visible && active && focused
    val light = if (foreground && allowMotion) rememberInfiniteTransition(label = "Reading light") else null
    // Separate periods keep the slower reflection continuous when the pools complete a turn.
    val drift = light?.animateFloat(
        initialValue = 0f, targetValue = (2 * Math.PI).toFloat(),
        animationSpec = infiniteRepeatable(tween(6684, easing = LinearEasing)), label = "Light position",
    )
    val reflection = light?.animateFloat(
        initialValue = 0f, targetValue = (2 * Math.PI).toFloat(),
        animationSpec = infiniteRepeatable(tween(10610, easing = LinearEasing)), label = "Reflection",
    )
    Box(
        modifier.onVisibilityChanged(minFractionVisible = 0.1f) { visible = it }.drawWithCache {
            fun pool(color: Color, radius: Float) = Brush.radialGradient(
                0f to color, 0.32f to color.copy(alpha = 0.82f), 1f to color.copy(alpha = 0f),
                center = Offset.Zero, radius = radius,
            )
            val glow = pool(tones[1], 0.53f)
            val heat = pool(tones[2], 0.73f)
            val wash = pool(tones[3], 0.62f)
            val clear = tones[1].copy(alpha = 0f)
            val shine = Brush.linearGradient(
                listOf(clear, tones[1].copy(alpha = 0.52f), clear),
                start = Offset(-0.26f, 0.40f), end = Offset(0.26f, 0.60f),
            )
            onDrawBehind {
                drawRect(if (colors.highContrast) colors.raised else tones[0])
                if (!colors.highContrast) {
                    val phase = drift?.value ?: 0f
                    val x = sin(phase)
                    val y = cos(phase)
                    fun poolAt(brush: Brush, dx: Float, dy: Float) {
                        withTransform({
                            translate(size.width * (0.5f + dx), size.height * (0.5f + dy))
                            scale(size.width, size.height, Offset.Zero)
                        }) { drawCircle(brush, radius = 1f, center = Offset.Zero) }
                    }
                    poolAt(heat, 0.43f * y, -0.38f * x)
                    poolAt(wash, -0.47f * y, 0.36f * x)
                    poolAt(glow, 0.44f * x, 0.35f * y)
                    val sweep = 0.5f + 0.64f * sin(reflection?.value ?: 0f)
                    withTransform({
                        translate(size.width * sweep, 0f)
                        scale(size.width, size.height, Offset.Zero)
                    }) { drawRect(shine, topLeft = Offset(-sweep, 0f), size = Size(1f, 1f)) }
                }
            }
        },
    )
}
