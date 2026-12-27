package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.inset
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.rememberAppCoverPileState
import com.example.unifiedreader.ui.components.rememberLoopCoverGround
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The two layers of a list's page: the colour of its first book at the back and the sheet with the books in front.
 * [grid]'s first item is the header; the sheet begins under it and goes up over the colour as the list is scrolled.
 * On the way out of the folder the sheet is still below the screen. Read while drawing and laying layers only.
 */
@Stable
internal class ListPageSheet(private val grid: LazyGridState, private val topPadding: Float, private val flight: ListFlight?) {
    /** Where the header ends, from the top of the page. */
    val edge: Float
        get() {
            val seen = grid.layoutInfo.visibleItemsInfo
            val header = seen.firstOrNull()?.takeIf { it.index == 0 } ?: return if (seen.isEmpty()) topPadding else 0f
            return (topPadding + header.offset.y + header.size.height).coerceAtLeast(0f)
        }

    /** How far the sheet is still below its place. */
    val lift: Float
        get() {
            if (flight == null || !flight.isFlying || flight.plan == null) return 0f
            return sheetBelow(flight.progress) * (grid.layoutInfo.viewportSize.height - edge)
        }

    /** What the colour fills: the folder on its way to the whole page. */
    fun colour(size: Size): Rect {
        val page = Rect(Offset.Zero, size)
        val plan = flight?.plan ?: return page
        return if (flight.isFlying) between(plan.folder, page, flight.progress) else page
    }
}

@Composable
internal fun rememberListPageSheet(grid: LazyGridState, topPadding: Dp): ListPageSheet {
    val density = LocalDensity.current
    val flight = LocalListFlight.current
    return remember(grid, topPadding, density, flight) { ListPageSheet(grid, with(density) { topPadding.toPx() }, flight) }
}

/** Draws both layers. Without [tones] the list is empty and its colour is the plain raised surface. */
@Composable
internal fun ListPageGround(sheet: ListPageSheet, tones: LoopCoverTones?, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    val ground = if (tones == null) null else rememberLoopCoverGround(rememberAppCoverPileState(count = 1), listOf(tones))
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
                val round = CornerRadius(minOf(corner, top))
                val whole = Size(size.width, size.height - top + corner)
                drawRoundRect(colors.background, Offset(0f, top), whole, round)
                val line = 1.dp.toPx()
                if (top > 0f) drawRoundRect(colors.hair, Offset(-line / 2, top), Size(size.width + line, whole.height), round, Stroke(line))
            }
        },
    )
}

private val SheetCorner = 26.dp
