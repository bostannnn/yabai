package com.example.unifiedreader.ui.components

import android.animation.ValueAnimator
import androidx.compose.animation.core.AnimationSpec
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.GraphicsLayerScope
import androidx.compose.ui.graphics.Paint
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.Measurable
import androidx.compose.ui.layout.MeasureResult
import androidx.compose.ui.layout.MeasureScope
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.node.LayoutAwareModifierNode
import androidx.compose.ui.node.LayoutModifierNode
import androidx.compose.ui.node.ModifierNodeElement
import androidx.compose.ui.node.requireDensity
import androidx.compose.ui.platform.InspectorInfo
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.withContext

/**
 * How far one open sheet has come in from its edge. Everything that moves with it (the page behind, a sheet it
 * covers, its own rows) reads this while drawing, so a sheet that opens recomposes nothing.
 */
@Stable
internal class SheetMotion {
    private var source by mutableStateOf<() -> Float>({ 0f })

    /** The edge it belongs to: the right side on a wide window, otherwise the bottom. */
    var fromSide by mutableStateOf(false)

    /** False while animations are switched off: then the sheet only fades and nothing around it moves. */
    var moves by mutableStateOf(true)

    /** False over a book, where the passage stays put, and for a cover that opens into its own page. */
    var pushesPage by mutableStateOf(true)

    /** 0 at its edge, 1 at rest. */
    val progress: Float get() = source().coerceIn(0f, 1f)

    /** What is left of the way in, for the rows that arrive after their sheet. */
    val late: Float get() = if (moves) 1f - progress else 0f

    /** The header leads and the rest follows it; until a header is placed the sheet moves as one piece. */
    var headerBottom by mutableFloatStateOf(0f)

    /** Sheets whose rows carry [followsSheet] move them one by one instead of as one block. */
    var ownRows = 0

    var body: LayoutCoordinates? = null

    fun follow(progress: () -> Float) { source = progress }
}

internal val LocalSheetMotion = staticCompositionLocalOf<SheetMotion?> { null }

/** Android's "Remove animations" (and a developer's animator scale of 0). */
internal fun animationsOff(): Boolean = !ValueAnimator.areAnimatorsEnabled()

/**
 * With animations switched off Compose ends every animation at once. A sheet still fades then: a window that
 * appears between two frames is harder to follow than a short fade, and a fade moves nothing.
 */
internal suspend fun fadeWithAnimationsOff(animate: suspend (AnimationSpec<Float>) -> Unit) =
    withContext(FullSpeed) { animate(tween(StillFadeMillis, easing = LinearEasing)) }

private object FullSpeed : MotionDurationScale { override val scaleFactor = 1f }

/**
 * A row of a sheet: it arrives just after the sheet that carries it, and the lower ones later. Outside a sheet it
 * does nothing. A sheet that puts this on its rows puts it on all of them, label and foot included; the others
 * let [SheetBody] bring everything under their header in as one block.
 */
@Composable
fun Modifier.followsSheet(): Modifier {
    val motion = LocalSheetMotion.current ?: return this
    return this then FollowsSheetElement(motion)
}

private data class FollowsSheetElement(val motion: SheetMotion) : ModifierNodeElement<FollowsSheetNode>() {
    override fun create() = FollowsSheetNode(motion)
    override fun update(node: FollowsSheetNode) { node.follow(motion) }
    override fun InspectorInfo.inspectableProperties() { name = "followsSheet" }
}

private class FollowsSheetNode(private var motion: SheetMotion) : Modifier.Node(), LayoutModifierNode, LayoutAwareModifierNode {
    private var place = 0f

    override fun onAttach() { motion.ownRows++ }
    override fun onDetach() { motion.ownRows-- }

    fun follow(next: SheetMotion) {
        if (next === motion) return
        motion.ownRows--
        next.ownRows++
        motion = next
    }

    override fun MeasureScope.measure(measurable: Measurable, constraints: Constraints): MeasureResult {
        val row = measurable.measure(constraints)
        return layout(row.width, row.height) { row.placeWithLayer(0, 0) { rowFollows(motion, place) } }
    }

    /** Asked here and not while placing: a row that reads its own coordinates there is laid out on every step. */
    override fun onPlaced(coordinates: LayoutCoordinates) {
        val body = motion.body?.takeIf(LayoutCoordinates::isAttached) ?: return
        // Scrolling a sheet at rest must not ask where its rows are.
        if (Snapshot.withoutReadObservation { motion.late } > 0f) {
            place = sheetRowPlace(body.localPositionOf(coordinates).y, requireDensity())
        }
    }
}

/** Which row it is by where it stands, so a grid's neighbours arrive together. */
internal fun sheetRowPlace(top: Float, density: Density): Float =
    with(density) { ((top - RowsStart.toPx()) / RowPitch.toPx()).coerceIn(0f, LastLateRow) }

private fun GraphicsLayerScope.rowFollows(motion: SheetMotion, place: Float) {
    val late = motion.late
    if (late <= 0f) return
    if (motion.fromSide) translationX = late * sideDelay(place).toPx() else translationY = late * bottomDelay(place).toPx()
    alpha = (1f - late * FadeLead).coerceAtLeast(0f)
    compositingStrategy = CompositingStrategy.ModulateAlpha
}

internal fun bottomDelay(place: Float): Dp = 24.dp + 26.dp * place
internal fun sideDelay(place: Float): Dp = 30.dp + 22.dp * place

/** Where the header ends. Everything under it is a row of the sheet. */
internal fun Modifier.leadsSheet(motion: SheetMotion?): Modifier = if (motion == null) {
    this
} else {
    onPlaced { header ->
        val body = motion.body?.takeIf(LayoutCoordinates::isAttached) ?: return@onPlaced
        if (motion.headerBottom == 0f) motion.headerBottom = body.localPositionOf(header).y + header.size.height
    }
}

/** For a sheet whose rows don't move by themselves: what is under its header follows in one block. */
internal fun Modifier.blockFollowsSheet(motion: SheetMotion): Modifier = onPlaced { motion.body = it }.drawWithContent {
    val late = motion.late
    val header = motion.headerBottom
    if (late <= 0f || motion.ownRows > 0 || header <= 0f) {
        drawContent()
        return@drawWithContent
    }
    clipRect(bottom = header) { this@drawWithContent.drawContent() }
    val alpha = 1f - late * FadeLead
    if (alpha <= 0f) return@drawWithContent
    val x = if (motion.fromSide) late * sideDelay(BlockPlace).toPx() else 0f
    val y = if (motion.fromSide) 0f else late * bottomDelay(BlockPlace).toPx()
    drawContext.canvas.saveLayer(Rect(0f, header, size.width, size.height), Paint().apply { this.alpha = alpha })
    translate(x, y) { clipRect(top = header) { this@drawWithContent.drawContent() } }
    drawContext.canvas.restore()
}

private const val StillFadeMillis = 160
private val RowsStart = 72.dp
private val RowPitch = 56.dp
private const val LastLateRow = 9f
private const val BlockPlace = 2f
private const val FadeLead = 1.15f
