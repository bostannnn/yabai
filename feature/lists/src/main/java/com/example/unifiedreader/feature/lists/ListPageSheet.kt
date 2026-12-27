package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.inset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.library.LendLibraryGround
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.rememberAppCoverPileState
import com.example.unifiedreader.ui.components.rememberLoopCoverGround
import com.example.unifiedreader.ui.components.rememberLoopCoverTones
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The two layers of a list's page: the colour of its first book at the back and the sheet with the books in front.
 * [grid]'s first item is the header; the sheet begins under it and goes up over the colour as the list is scrolled.
 * On the way out of the folder the sheet is still below the screen. Read while drawing and laying layers only.
 */
@Stable
internal class ListPageSheet(
    private val grid: LazyGridState,
    private val bar: Float,
    private val flight: ListFlight?, private val empty: Boolean,
) {
    val header: ListHeaderPose
        get() {
            val info = grid.layoutInfo
            val top = info.visibleItemsInfo.firstOrNull { it.index == 0 }
            if (top == null) return ListHeaderPose(0f, 0f, if (info.totalItemsCount == 0) 1f else 0f)
            val room = (info.viewportSize.height - info.afterContentPadding).coerceAtLeast(1)
            return listHeaderPose(top.size.height, room, -top.offset.y)
        }

    val gone by derivedStateOf { !empty && header.alpha == 0f }
    val scrolled: Boolean get() = if (empty) edge < bar else gone
    val edge: Float
        get() = if (empty) {
            val top = grid.layoutInfo.visibleItemsInfo.firstOrNull { it.index == 0 }
            if (top == null) 0f else (bar + top.offset.y + top.size.height).coerceAtLeast(0f)
        } else bar + header.remaining

    /** How far the sheet is still below its place. */
    val lift: Float
        get() {
            if (flight == null || !flight.isFlying || flight.plan == null) return 0f
            return sheetBelow(flight.progress) * ((grid.layoutInfo.viewportSize.height + (if (empty) 0f else bar) - edge).coerceAtLeast(0f))
        }

    /** The colour has come up to the edges of the window: from there the back layer takes it over, under the rail too. */
    val coversWindow: Boolean get() = flight == null || !flight.isFlying || flight.isUnderClock

    /** What the colour fills: the folder on its way to the whole page. */
    fun colour(size: Size): Rect {
        val page = Rect(Offset.Zero, size)
        val plan = flight?.plan ?: return page
        return if (flight.isFlying) flightWindow(plan.folder, page, flight.progress) else page
    }
}

@Composable
internal fun rememberListPageSheet(grid: LazyGridState, topPadding: Dp, empty: Boolean): ListPageSheet {
    val density = LocalDensity.current
    val flight = LocalListFlight.current
    return remember(grid, topPadding, density, flight, empty) {
        ListPageSheet(grid, with(density) { topPadding.toPx() }, flight, empty)
    }
}

/** Draws both layers. Without [tones] the list is empty and its colour is the plain raised surface. */
@Composable
internal fun ListPageGround(sheet: ListPageSheet, tones: LoopCoverTones?, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    val alone = rememberAppCoverPileState(count = 1)
    val ground = if (tones == null) null else rememberLoopCoverGround(alone, listOf(tones))
    if (tones != null) LendLibraryGround(rememberLoopCoverTones(alone, listOf(tones))) { sheet.coversWindow }
    Spacer(
        modifier.drawBehind {
            val corner = SheetCorner.toPx()
            val top = sheet.edge + sheet.lift
            val colour = sheet.colour(size)
            val bottom = minOf(colour.bottom, top + corner)
            if (bottom > colour.top) {
                inset(colour.left, colour.top, size.width - colour.right, size.height - bottom) {
                    if (ground != null) ground() else drawRect(colors.raised)
                }
            }
            if (top < size.height) {
                val round = CornerRadius(if (tones == null) minOf(corner, top) else corner)
                val whole = Size(size.width, size.height - top + corner)
                drawRoundRect(colors.background, Offset(0f, top), whole, round)
                val line = 1.dp.toPx()
                if (top > 0f) drawRoundRect(colors.hair, Offset(-line / 2, top), Size(size.width + line, whole.height), round, Stroke(line))
            }
        },
    )
}

private val SheetCorner = 26.dp

internal data class ListHeaderPose(val remaining: Float, val translation: Float, val alpha: Float)

/** Let the last action of a tall header come into reach before holding it still. */
internal fun listHeaderPose(height: Int, room: Int, scroll: Int): ListHeaderPose {
    val travel = minOf(height, room).coerceAtLeast(1)
    val left = (height - scroll).coerceAtLeast(0)
    val held = (travel - left).coerceAtLeast(0)
    return ListHeaderPose(left.toFloat(), held.toFloat(), (1f - held / (travel * FadeBy)).coerceIn(0f, 1f))
}

/** Keep the buttons in the scrolling grid. Clip their hit area at the paper and stop placing them once invisible. */
internal fun Modifier.behindSheet(sheet: ListPageSheet): Modifier = layout { measurable, constraints ->
    val header = measurable.measure(constraints)
    layout(header.width, header.height) { if (!sheet.gone) header.place(0, 0) }
}.graphicsLayer {
    val pose = sheet.header
    translationY = pose.translation
    alpha = pose.alpha
    clip = true
    shape = HeaderWindow(size.height - pose.translation)
}

private class HeaderWindow(private val height: Float) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline =
        Outline.Rectangle(Rect(0f, 0f, size.width, minOf(size.height, height)))
}

/** Keep the two corners clear even when covers scroll past the top of the grid. */
internal fun Modifier.roundSheetEdge(): Modifier {
    val outline = Path()
    return drawWithContent {
        val corner = CornerRadius(SheetCorner.toPx())
        outline.rewind()
        outline.addRoundRect(RoundRect(0f, 0f, size.width, size.height + 2 * corner.y, corner))
        clipPath(outline) { this@drawWithContent.drawContent() }
    }
}

private const val FadeBy = 0.6f
