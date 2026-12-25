package com.example.unifiedreader.ui.components

import android.animation.ValueAnimator
import androidx.compose.animation.animateColorAsState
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.layout.onVisibilityChanged
import androidx.compose.ui.platform.LocalWindowInfo
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.Hsl
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.contrastRatio
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.sin

val LoopReadingInk = Color(0xFF141213)

private const val MinimumChroma = 0.075f
private const val MinimumContrast = 5.5
private const val LightnessLimit = 0.96f
private const val LightnessStep = 0.025f
private const val SimilarHue = 10f
private const val FullCircle = 360f
private const val PaperThreshold = 0.5f
private val Silver = Hsl(205f, 0.10f, 0.81f)
private val Pewter = Silver.copy(l = 0.64f)
private val Ivory = Hsl(44f, 0.24f, 0.98f)
private val Steel = Hsl(208f, 0.13f, 0.56f)
private val WarmFoil = Hsl(37f, 0.34f, 0.80f)
private const val BlueStart = 204f
private const val BlueEnd = 304f
private const val GlowShift = 22f
private const val ShadeShift = 19f
private const val WashShift = 7f
private const val InkSaturation = 0.95f
private class LightLevels(val base: Float, val glow: Float, val shade: Float, val wash: Float)
private val BlueLevels = LightLevels(0.76f, 0.88f, 0.70f, 0.82f)
private val RoseLevels = LightLevels(0.72f, 0.82f, 0.67f, 0.78f)
private val DefaultLevels = LightLevels(0.64f, 0.82f, 0.64f, 0.78f)
private const val RedEnd = 15f
private const val FoilSaturation = 0.68f

private fun Hsl.muted() = s * (1f - abs(2f * l - 1f)) < MinimumChroma

private fun Hsl.readableTone(): Color {
    var color = this
    while (color.l < LightnessLimit && contrastRatio(color.toArgb(), LoopReadingInk.toArgb()) < MinimumContrast) {
        color = color.copy(l = color.l + LightnessStep)
    }
    return Color(color.toArgb())
}

// Use Loop's four light sources. Preserve a distinct second jacket colour in the glow.
private fun jacketLight(hue: Float, second: Hsl): List<Color> {
    val distance = abs(hue - second.h)
    val related = minOf(distance, FullCircle - distance) <= SimilarHue
    val glowHue = if (second.muted() || related) hue + GlowShift else second.h
    val light = when {
        hue > BlueStart && hue < BlueEnd -> BlueLevels
        hue < RedEnd || hue >= BlueEnd -> RoseLevels
        else -> DefaultLevels
    }
    return listOf(
        Hsl(hue, InkSaturation, light.base), Hsl(glowHue, 1f, light.glow),
        Hsl(hue - ShadeShift, 1f, light.shade), Hsl(hue + WashShift, 1f, light.wash),
    ).map { it.readableTone() }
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
    return jacketLight(if (main.muted()) second.h else main.h, second)
}

/** Cache the three radial gradients. Only their transforms change on each frame. */
@Composable
fun LoopAmbientField(cover: AppCoverSwatches?, modifier: Modifier = Modifier, active: Boolean = true, pane: Boolean = false) {
    val colors = LocalLoopColors.current
    // A cover's colours arrive after the first frame: the light turns to them instead of switching.
    val tones = remember(cover, colors.action) { readingLightTones(cover, colors.action) }
        .map { tone -> animateColorAsState(tone, AppMotion.effects(), label = "Reading light tone") }
    var visible by remember { mutableStateOf(false) }
    val focused = LocalWindowInfo.current.isWindowFocused
    val allowMotion = !colors.highContrast && ValueAnimator.areAnimatorsEnabled()
    val foreground = visible && active && focused
    val light = if (foreground && allowMotion) rememberInfiniteTransition(label = "Reading light") else null
    // One revolution at Loop’s 0.89 radians per second.
    val drift = light?.animateFloat(
        initialValue = 0f, targetValue = (2 * Math.PI).toFloat(),
        animationSpec = infiniteRepeatable(tween(7060, easing = LinearEasing)), label = "Light position",
    )
    Box(
        modifier.onVisibilityChanged(minFractionVisible = 0.1f) { visible = it }.drawWithCache {
            fun pool(color: Color, radius: Float) = Brush.radialGradient(
                0f to color, 1f to color.copy(alpha = 0f),
                center = Offset.Zero, radius = radius,
            )
            val glow = pool(tones[1].value, 0.49f * 1.55f)
            val heat = pool(tones[2].value, 0.48f * if (pane) 1.65f else 1.38f)
            val wash = pool(tones[3].value, 0.45f * if (pane) 0.96f else 1.23f)
            onDrawBehind {
                drawRect(if (colors.highContrast) colors.raised else tones[0].value)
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
                    poolAt(glow, 0.36f * y, 0.34f * x)
                    poolAt(heat, 0.39f * x, -0.35f * y)
                    poolAt(wash, -0.39f * x, 0.33f * y)
                }
            }
        },
    )
}
