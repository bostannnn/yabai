package com.example.unifiedreader.ui.components

import android.graphics.BlurMaskFilter
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Canvas
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.GraphicsLayerScope
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.shadow.Shadow
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.layout.MeasurePolicy
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.roundToInt

/**
 * Covers lying on each other around the one in front: the neighbours at 80 % and 67 %, darker, at most five in all.
 * It draws covers and knows nothing about books: [cover] fills one of [coverSize] for an index of [state], [shape]
 * is its outline. As wide as its place and as high as a cover; let the shadows under it out. While it moves the covers
 * spread until they stand clear of each other, and lie back together on the book it stops at.
 *
 * A swipe (or anything else that moves [state]) and [gathered] only move layers and redraw: the covers are composed
 * and laid out again once per book, never per frame. [gathered] slides the neighbours in behind the front cover and
 * fades them out, from 0 to 1; it is read while drawing. To move the pile as a whole, put a `graphicsLayer` on it.
 *
 * [isAway] leaves a cover's place empty, with its shadow and edge, while a film has the book in its hand.
 * [coverAlpha] fades that whole place, including the shadow, as a cover returns.
 *
 * The touches ([appCoverPileSwipe]) and what TalkBack reads ([appCoverPileSemantics]) are modifiers of their own.
 */
@Composable
fun AppCoverPile(
    state: AppCoverPileState,
    coverSize: DpSize,
    modifier: Modifier = Modifier,
    gathered: () -> Float = { 0f },
    isAway: (index: Int) -> Boolean = { false },
    shape: (Int) -> Shape = { AppCoverShape.shape },
    coverAlpha: (index: Int) -> Float = { 1f },
    cover: @Composable BoxScope.(index: Int) -> Unit,
) {
    val front = state.front
    val lying = appCoverPileWindow(front, state.count)
    val gathering by rememberUpdatedState(gathered)
    val away by rememberUpdatedState(isAway)
    val opacity by rememberUpdatedState(coverAlpha)
    // Kept, so a caller that recomposes for a reason of its own doesn't have the covers laid out again.
    val policy = remember(state, coverSize, lying, front) {
        pilePolicy(state, coverSize, lying, { gathering() }) { if (away(it)) 0f else opacity(it) }
    }
    Layout(
        modifier = modifier,
        content = {
            lying.forEach { index ->
                key(index) { PiledCover(state, index, shape(index)) { cover(index) } }
            }
        },
        measurePolicy = policy,
    )
}

private fun pilePolicy(
    state: AppCoverPileState,
    coverSize: DpSize,
    lying: List<Int>,
    gathered: () -> Float,
    coverAlpha: (Int) -> Float,
) = MeasurePolicy { covers, constraints ->
    val size = Constraints.fixed(coverSize.width.roundToPx(), coverSize.height.roundToPx())
    val placeables = covers.map { it.measure(size) }
    val width = if (constraints.hasBoundedWidth) constraints.maxWidth else size.maxWidth
    val toEnd = if (layoutDirection == LayoutDirection.Ltr) 1f else -1f
    layout(width, constraints.constrainHeight(size.maxHeight)) {
        placeables.forEachIndexed { at, placeable ->
            val index = lying[at]
            val rank = abs(pileDistance(index, state.front.toFloat(), state.count)).roundToInt()
            placeable.placeWithLayer((width - placeable.width) / 2, 0, zIndex = -rank.toFloat()) {
                val opacity = coverAlpha(index)
                pileLayer(state.distance(index), state.spread, state.count, toEnd, gathered())
                alpha *= opacity
            }
        }
    }
}

private fun GraphicsLayerScope.pileLayer(distance: Float, spread: Float, count: Int, toEnd: Float, gathered: Float) {
    // The front cover stays while its neighbours gather behind it; in between a swipe has a bit of both.
    val behind = (abs(distance) * 2).coerceAtMost(1f)
    val scale = pileScale(distance)
    scaleX = scale
    scaleY = scale
    translationX = toEnd * size.width * pileOffset(distance, spread) * (1f - behind * pileRamp(gathered, 0f, 1f))
    alpha = pileAlpha(distance, count) * (1f - behind * pileRamp(gathered, FadeStart, FadeEnd))
    // An offscreen buffer would cut off the shadow outside the cover.
    compositingStrategy = CompositingStrategy.ModulateAlpha
}

@Composable
private fun PiledCover(state: AppCoverPileState, index: Int, shape: Shape, cover: @Composable BoxScope.() -> Unit) {
    val colors = LocalLoopColors.current
    Box {
        if (!colors.highContrast) {
            Spacer(
                Modifier.matchParentSize()
                    .graphicsLayer {
                        alpha = pileCast(state.distance(index))
                        compositingStrategy = CompositingStrategy.ModulateAlpha
                    }
                    .longCast(shape)
                    .dropShadow(shape, ShortCast),
            )
        }
        Box(
            Modifier.matchParentSize()
                .then(if (colors.highContrast) Modifier.border(1.dp, colors.onBackground, shape) else pileFinish(state, index, shape))
                .clip(shape),
            content = cover,
        )
    }
}

/**
 * The soft shadow under a cover. `dropShadow` stops at its blur radius, where this wide a blur still shows: on a
 * coloured ground that is a hard edge around the cover. This one is drawn once, small, with room to fade out.
 */
internal fun Modifier.longCast(
    shape: Shape,
    blur: Dp = CastBlur,
    insetBy: Dp = CastInset,
    drop: Dp = CastDrop,
    shadowColor: Color = Color.Black.copy(alpha = CastAlpha),
) = drawWithCache {
    val spread = blur * CastReach
    val picture = Size(size.width + 2 * spread.toPx(), size.height + 2 * spread.toPx())
    val image = ImageBitmap(ceil(picture.width / CastDetail).toInt(), ceil(picture.height / CastDetail).toInt())
    val inset = insetBy.toPx()
    val cast = Paint().apply {
        color = shadowColor
        // The blur's sigma is 0.577 of the radius a mask filter takes.
        asFrameworkPaint().maskFilter = BlurMaskFilter(blur.toPx() / SigmaOfRadius, BlurMaskFilter.Blur.NORMAL)
    }
    Canvas(image).apply {
        scale(image.width / picture.width, image.height / picture.height)
        translate(spread.toPx() + inset, spread.toPx() + inset)
        drawOutline(shape.createOutline(Size(size.width - 2 * inset, size.height - 2 * inset), layoutDirection, this@drawWithCache), cast)
    }
    onDrawBehind {
        translate(-spread.toPx(), drop.toPx() - spread.toPx()) {
            drawImage(image, dstSize = IntSize(picture.width.roundToInt(), picture.height.roundToInt()))
        }
    }
}

/** The light edge of a cover, and the dark that lies over it behind the front. */
private fun pileFinish(state: AppCoverPileState, index: Int, shape: Shape) = Modifier.drawWithCache {
    val outline = shape.createOutline(size, layoutDirection, this)
    val edge = Stroke(1.dp.toPx())
    onDrawWithContent {
        drawContent()
        drawOutline(outline, Edge, style = edge)
        val shade = pileShade(state.distance(index))
        if (shade > 0f) drawOutline(outline, Shade, alpha = shade)
    }
}

/** Front, two visible neighbours and one ready to enter on either side. Preserve index order for equal layers. */
fun appCoverPileWindow(front: Int, count: Int): List<Int> =
    if (count <= BooksReady * 2 + 1) (0 until count).toList()
    else (-BooksReady..BooksReady).map { (front + it).mod(count) }.sorted()

private const val BooksReady = 3
private const val FadeStart = 0.24f
private const val FadeEnd = 0.84f
private val Edge = Color.White.copy(alpha = 0.18f)
private val Shade = Color(0xFF0A0810)
private val ShortCast = Shadow(radius = 5.dp, color = Color.Black, offset = DpOffset(0.dp, 2.dp), alpha = 0.3f)

/** The long shadow: its blur (sigma), how many times that it reaches, how much smaller than the cover it starts, and its fall. */
private val CastBlur = 14.dp
private const val CastReach = 3
private val CastInset = 8.dp
private val CastDrop = 22.dp
private const val CastAlpha = 0.5f
private const val CastDetail = 4f
private const val SigmaOfRadius = 0.577f
