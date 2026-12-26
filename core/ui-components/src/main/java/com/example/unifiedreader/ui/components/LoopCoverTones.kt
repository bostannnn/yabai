package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Immutable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.Hsl
import com.example.unifiedreader.ui.theme.LoopColors
import com.example.unifiedreader.ui.theme.contrastRatio
import kotlin.math.abs
import kotlin.math.min
import kotlin.math.pow

/**
 * The deep colours behind the books you are reading, three tones of one cover's hue: [deep] is the ground,
 * [glow] the light behind the cover and [night] the lower edge. White text reads on each of them, in light
 * themes too. [LoopCoverField] draws them.
 */
@Immutable
data class LoopCoverTones(val deep: Color, val glow: Color, val night: Color)

/**
 * The tones for [cover], of the colour that leads on it. A cover without colour, and one not read yet (null),
 * gets a neutral slate.
 */
fun loopCoverTones(cover: AppCoverSwatches?): LoopCoverTones =
    cover?.leadingColour()?.let { loopCoverTonesOf(it.h, vividness(it)) } ?: SlateTones

internal fun loopCoverTonesOf(hue: Float, vividness: Float = 1f): LoopCoverTones =
    (if (hue >= WarmStart && hue < WarmEnd) WarmHues else MostHues).at(hue, vividness)

/** Sage, fog and slate blue keep a part of their quiet: at full strength their ground looks painted beside the cover. */
private fun vividness(colour: Hsl) = QuietShare + (1f - QuietShare) * (colour.s / VividSaturation).coerceAtMost(1f)

/** Text on the tones: white in every theme. In High Contrast the ground is plain, so the theme's own ink. */
val LoopColors.coverInk: Color get() = if (highContrast) onBackground else Color.White

/** The second line on the tones, such as the author. */
val LoopColors.coverSecondInk: Color get() = if (highContrast) onBackground else Color.White.copy(alpha = SecondInkAlpha)

/**
 * The accent alone won't do for a whole wall of colour: it is the most vivid colour, so two orange berries would
 * turn a green book's ground brown. The two main colours count by their size, vivid ones count more, and
 * neighbouring hues count together. Paper isn't a colour, and neither is almost black.
 */
private fun AppCoverSwatches.leadingColour(): Hsl? {
    val main = listOf(ambient to AmbientShare, ambientSecond to SecondShare).filter { (argb, _) -> Hsl.of(argb).l <= PaperLightness }
    val colours = (main + listOfNotNull(accent?.let { it to AccentShare }))
        .map { (argb, share) -> Hsl.of(argb) to share }
        .filter { (colour, _) -> colour.chroma() >= MinimumChroma }
        .map { (colour, share) -> colour to share * colour.chroma().pow(VividPower) * (Dimmest + colour.brightest()) }
    val together = { one: Hsl -> colours.filter { (other, _) -> hueDistance(one.h, other.h) <= Neighbours }.map { it.second }.sum() }
    return colours.maxWithOrNull(compareBy({ together(it.first) }, { it.second }))?.first
}

private fun hueDistance(one: Float, other: Float) = abs(one - other).let { min(it, FullTurn - it) }

private fun Hsl.chroma() = s * (1f - abs(2f * l - 1f))

private fun Hsl.brightest() = l + chroma() / 2

/** One tone of a hue, [turn] degrees beside it. It starts [from] a lightness and goes darker until white text has a contrast of [least]. */
private class Tone(private val turn: Float, private val saturation: Float, private val from: Int, private val least: Double) {
    // Green and yellow look brighter than blue at the same lightness, so they end darker.
    fun at(hue: Float, vividness: Float): Color {
        val steps = (from downTo DarkestPercent).map { percent -> Hsl(hue + turn, saturation * vividness, percent / OneHundred).toArgb() }
        return Color(steps.firstOrNull { contrastRatio(it, White) >= least } ?: steps.last())
    }
}

private class Recipe(private val deep: Tone, private val glow: Tone, private val night: Tone) {
    fun at(hue: Float, vividness: Float = 1f) = LoopCoverTones(deep.at(hue, vividness), glow.at(hue, vividness), night.at(hue, vividness))
}

internal const val DeepContrast = 8.0
internal const val GlowContrast = 5.8
private const val White = 0xFFFFFFFF.toInt()
internal const val SecondInkAlpha = 0.86f
private const val WarmStart = 15f
private const val WarmEnd = 78f
private const val DarkestPercent = 6
private const val MinimumChroma = 0.06f
private const val PaperLightness = 0.72f
private const val VividPower = 2.1f
private const val Dimmest = 0.35f
private const val QuietShare = 0.5f
private const val VividSaturation = 0.4f
private const val Neighbours = 30f
private const val FullTurn = 360f

// How much of a cover each of the three usually takes: the swatches don't say.
private const val AmbientShare = 0.5f
private const val SecondShare = 0.2f
private const val AccentShare = 0.01f
private const val OneHundred = 100f

private val MostHues = Recipe(
    deep = Tone(turn = 0f, saturation = 0.46f, from = 22, least = DeepContrast),
    glow = Tone(turn = 14f, saturation = 0.60f, from = 40, least = GlowContrast),
    night = Tone(turn = -19f, saturation = 0.52f, from = 13, least = DeepContrast),
)

/** Yellow and orange go towards copper, or they turn into mud. */
private val WarmHues = Recipe(
    deep = Tone(turn = -12f, saturation = 0.68f, from = 25, least = DeepContrast),
    glow = Tone(turn = -2f, saturation = 0.76f, from = 44, least = GlowContrast),
    night = Tone(turn = -24f, saturation = 0.56f, from = 12, least = DeepContrast),
)

private const val SlateHue = 222f
private val SlateTones = Recipe(
    deep = Tone(turn = 0f, saturation = 0.14f, from = 22, least = DeepContrast),
    glow = Tone(turn = 0f, saturation = 0.12f, from = 40, least = GlowContrast),
    night = Tone(turn = 0f, saturation = 0.18f, from = 12, least = DeepContrast),
).at(SlateHue)
