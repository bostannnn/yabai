package com.example.unifiedreader.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.withTransform
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.abs

/**
 * The deep colour behind a pile of books: the colours of the one in front, turning into the next one's as the
 * pile moves. It stands still by itself. [tones] holds one entry for each book of [state]; an entry that changes,
 * because its cover has only now been read, eases in. High Contrast gets the plain raised surface.
 *
 * Only a change of front moves the colour window. The fractional position is read while drawing.
 */
@Composable
fun LoopCoverField(state: AppCoverPileState, tones: List<LoopCoverTones>, modifier: Modifier = Modifier) {
    Spacer(modifier.drawBehind(rememberLoopCoverGround(state, tones)))
}

/** The drawing of [LoopCoverField], for a second place that shows another part of the same colour. */
@Composable
fun rememberLoopCoverGround(state: AppCoverPileState, tones: List<LoopCoverTones>): DrawScope.() -> Unit {
    val colors = LocalLoopColors.current
    val now = rememberLoopCoverTones(state, tones)
    if (colors.highContrast) return remember(colors) { { drawRect(colors.raised) } }
    return remember(now) { { drawCoverTones(now()) } }
}

/** The colours of [LoopCoverField] at this moment, for a place that draws them itself. Read them while drawing. */
@Composable
fun rememberLoopCoverTones(state: AppCoverPileState, tones: List<LoopCoverTones>): () -> LoopCoverTones {
    val shown = appCoverPileWindow(state.front, tones.size).associateWith { index ->
        key(index) { easedTones(tones[index]) }
    }
    return remember(state, shown) {
        now@{
            val from = shown[state.front]?.now() ?: shown.values.firstOrNull()?.now() ?: return@now loopCoverTones(null)
            val lean = state.lean
            val next = shown[state.around(state.front + if (lean < 0f) -1 else 1)]?.now() ?: from
            from.mixedWith(next, pileRamp(abs(lean), 0f, 1f))
        }
    }
}

/** The colours of one cover, where there is no pile to swipe. */
@Composable
fun LoopCoverField(tones: LoopCoverTones, modifier: Modifier = Modifier) {
    LoopCoverField(rememberAppCoverPileState(count = 1), listOf(tones), modifier)
}

private data class EasedTones(val deep: State<Color>, val glow: State<Color>, val night: State<Color>) {
    fun now() = LoopCoverTones(deep.value, glow.value, night.value)
}

@Composable
private fun easedTones(tones: LoopCoverTones) = EasedTones(
    animateColorAsState(tones.deep, AppMotion.effects(), label = "Cover ground"),
    animateColorAsState(tones.glow, AppMotion.effects(), label = "Cover glow"),
    animateColorAsState(tones.night, AppMotion.effects(), label = "Cover night"),
)

/** The same as laying the other colours over these with an opacity of [share], without the second layer. */
internal fun LoopCoverTones.mixedWith(other: LoopCoverTones, share: Float): LoopCoverTones =
    if (share <= 0f) this else LoopCoverTones(mix(deep, other.deep, share), mix(glow, other.glow, share), mix(night, other.night, share))

// In sRGB, as overlaid colours mix. Two colours white text reads on can only give a third one it reads on.
private fun mix(from: Color, to: Color, share: Float) = Color(
    red = from.red + (to.red - from.red) * share,
    green = from.green + (to.green - from.green) * share,
    blue = from.blue + (to.blue - from.blue) * share,
)

// The pools are larger than the field, so it has to clip them itself.
internal fun DrawScope.drawCoverTones(tones: LoopCoverTones) = clipRect {
    drawRect(Brush.verticalGradient(listOf(tones.deep, tones.night)))
    drawPool(mix(tones.deep, tones.glow, SidePoolGlow), x = 0.04f, y = 0.40f, width = 0.80f, height = 0.44f)
    drawPool(tones.glow, x = 0.82f, y = 0.04f, width = 0.90f, height = 0.52f)
}

/** Light that fades out in an ellipse; the centre and the two radii are shares of the whole field. */
private fun DrawScope.drawPool(color: Color, x: Float, y: Float, width: Float, height: Float) {
    withTransform({
        translate(size.width * x, size.height * y)
        scale(size.width * width, size.height * height, Offset.Zero)
    }) {
        drawCircle(Brush.radialGradient(listOf(color, color.copy(alpha = 0f)), Offset.Zero, radius = 1f), radius = 1f, center = Offset.Zero)
    }
}

internal const val SidePoolGlow = 0.4f
