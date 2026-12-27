package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionOnScreen
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.toSize
import kotlin.math.PI
import kotlin.math.sin

internal val LocalSheetCover = staticCompositionLocalOf<SheetCoverFlight?> { null }

/**
 * The cover that was touched slips into its details, and back to its place when they close. The panel at the side is a
 * window of its own over the whole page, so it carries the cover both ways: it is the panel's own cover, drawn over
 * everything while the panel moves. The one on the page is out until then.
 */
@Stable
internal class SheetCoverFlight(private val tile: AppBookPlace) {
    private var stage: LayoutCoordinates? = null
    private var panel: LayoutCoordinates? = null
    private var inside: LayoutCoordinates? = null
    private var cover: LayoutCoordinates? = null
    private var picture by mutableStateOf<GraphicsLayer?>(null)
    private var progress: () -> Float = { 1f }

    /** The panel where it will rest, outside of the layers that move it... */
    val panelModifier = Modifier.onGloballyPositioned { panel = it }

    /** ...and inside of them. */
    val insideModifier = Modifier.onGloballyPositioned { inside = it }

    val coverModifier = Modifier.onGloballyPositioned { cover = it }.drawWithContent {
        val layer = picture
        if (layer != null && progress() < 1f && way() != null) {
            layer.record { this@drawWithContent.drawContent() }
        } else {
            drawContent()
        }
    }

    val stageModifier = Modifier.onGloballyPositioned { stage = it }.drawWithContent {
        drawContent()
        val layer = picture
        val share = progress()
        val way = if (layer != null && share < 1f) way() else null
        if (layer != null && way != null) {
            val at = way.at(share, Rise.toPx())
            withTransform({
                translate(at.left, at.top)
                scale(at.width / way.place.width, at.width / way.place.width, Offset.Zero)
            }) { drawLayer(layer) }
        }
    }

    fun board(layer: GraphicsLayer, travelled: () -> Float) {
        progress = travelled
        picture = layer
    }

    /** The page lets go of its cover once the panel's window shows it: until then both are in the same place. */
    suspend fun lift() {
        repeat(FramesToWait) {
            withFrameNanos {}
            if (it > 0 && way() != null) {
                tile.isInSheet = true
                return
            }
        }
    }

    /** The panel sets out: with its cover scrolled away, or the page's gone, each keeps its own. */
    fun setOut() {
        if (way() == null) tile.isInSheet = false
    }

    /** Home. The page shows its cover again under this one before the window goes. */
    suspend fun land() {
        if (!tile.isInSheet) return
        tile.isInSheet = false
        repeat(2) { withFrameNanos {} }
    }

    fun release() {
        picture = null
        tile.isInSheet = false
    }

    private fun way(): SheetCoverWay? {
        val spots = listOfNotNull(stage, panel, inside, cover).filter { it.isAttached }
        val home = tile.bounds()
        if (spots.size < SpotCount || home == null) return null
        val (stage, panel, inside) = spots
        val cover = spots.last()
        val seen = inside.localBoundingBoxOf(cover, clipBounds = true)
        val place = Rect(inside.localPositionOf(cover, Offset.Zero), cover.size.toSize())
        val from = home.translate(-stage.positionOnScreen())
        val isWhole = !place.isEmpty && seen.height >= place.height * Whole
        val isInSight = Rect(Offset.Zero, stage.size.toSize()).contains(from.center)
        return if (isWhole && isInSight) SheetCoverWay(from, place.translate(stage.localPositionOf(panel, Offset.Zero))) else null
    }
}

/** From its [home] on the page to its [place] in the panel at rest, both in the panel's window. */
internal data class SheetCoverWay(val home: Rect, val place: Rect) {
    /** It rises by [rise] on its way, and is home a moment before the panel is gone. */
    fun at(progress: Float, rise: Float): Rect {
        val share = pileRamp(progress, SheetGone, 1f)
        return lerp(home, place, share).translate(0f, -sin(share * PI).toFloat() * rise)
    }
}

@Composable
internal fun Modifier.sheetCoverStage(flight: SheetCoverFlight?, progress: () -> Float): Modifier {
    if (flight == null) return this
    val layer = rememberGraphicsLayer()
    DisposableEffect(flight, layer) {
        flight.board(layer, progress)
        onDispose { flight.release() }
    }
    LaunchedEffect(flight) { flight.lift() }
    return then(flight.stageModifier)
}

private const val SpotCount = 4
private const val FramesToWait = 12
private const val Whole = 0.98f
private val Rise = 22.dp
