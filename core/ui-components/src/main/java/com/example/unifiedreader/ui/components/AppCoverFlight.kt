package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.dp
import androidx.compose.ui.util.lerp
import kotlin.math.PI
import kotlin.math.sin

data class AppCoverPace(val delay: Float, val leaves: Float = CoverLeaves, val lands: Float = CoverLands) {
    companion object {
        val Folder = AppCoverPace(0.05f)
        val Pile = AppCoverPace(0.03f)
    }

    internal fun share(index: Int, progress: Float): Float =
        flightRamp(progress, leaves + index * delay, lands + index * delay)
}

data class AppCoverFlight(
    val index: Int,
    val from: Rect,
    val to: Rect,
    val shade: Float,
    val endShade: Float = 0f,
)

fun flightRamp(progress: Float, from: Float, to: Float): Float = pileRamp(progress, from, to)

fun between(from: Rect, to: Rect, share: Float) = Rect(
    lerp(from.left, to.left, share), lerp(from.top, to.top, share),
    lerp(from.right, to.right, share), lerp(from.bottom, to.bottom, share),
)

fun flightCover(
    cover: AppCoverFlight,
    progress: Float,
    arc: Float,
    pace: AppCoverPace,
    from: Rect = cover.from,
): Rect {
    val share = pace.share(cover.index, progress)
    val rise = sin(share * PI).toFloat() * arc * (1f - cover.index * ArcLess)
    return between(from, cover.to, share).translate(0f, -rise)
}

fun flightShade(cover: AppCoverFlight, progress: Float, pace: AppCoverPace): Float =
    lerp(cover.shade, cover.endShade, pace.share(cover.index, progress))

fun flightPileShade(rank: Int): Float = pileShade(rank.toFloat())

/** Measure at the destination once. A pile unfolding under a sheet can move the other end every frame. */
@Composable
fun FlyingCover(
    cover: AppCoverFlight,
    pace: AppCoverPace,
    progress: () -> Float,
    modifier: Modifier = Modifier,
    from: () -> Rect = { cover.from },
    picture: @Composable (Modifier) -> Unit,
) {
    val size = with(LocalDensity.current) { cover.to.size.toDpSize() }
    picture(
        modifier.size(size).graphicsLayer {
            val at = flightCover(cover, progress(), Arc.toPx(), pace, from())
            val scale = at.width / cover.to.width
            translationX = at.left
            translationY = at.top
            scaleX = scale
            scaleY = scale
            transformOrigin = TransformOrigin(0f, 0f)
        }.drawWithContent {
            drawContent()
            val dark = flightShade(cover, progress(), pace)
            if (dark > 0f) drawRoundRect(Color.Black.copy(alpha = dark), cornerRadius = CornerRadius(CoverCorner.toPx()))
        },
    )
}

private const val CoverLeaves = 0.02f
private const val CoverLands = 0.87f
private const val ArcLess = 0.2f
private val CoverCorner = 5.dp
private val Arc = 30.dp
