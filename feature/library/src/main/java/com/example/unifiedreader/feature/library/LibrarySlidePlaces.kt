package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.lerp
import com.example.unifiedreader.ui.components.pileRamp
import kotlin.math.abs

/*
 * Where the library's list and its covers are while it slides over the books beside it. Plain numbers: 0 is the open
 * pane, 1 the strip, and everything in between is drawn, never laid out.
 */

/** The list's places in a [window], from its start edge: beside the pane, beside the strip, or over both. */
@Immutable
internal data class LibrarySlidePlaces(val window: Dp, val pane: Dp, val strip: Dp = LibraryStrip) {
    /**
     * Where the list begins, with [cover] of the way over the books gone. It is laid out as wide as the window and pushed
     * so far, so beside the books its end hangs out.
     */
    fun edge(progress: Float, cover: Float = 0f): Dp = lerp(pane, strip, progress) * (1f - cover)

    /** How far the middle of what the window shows of the list lies before its middle beside the open pane. */
    fun middleShift(edge: Dp): Dp = (pane - edge) / 2

    /** How much of the list is in the window. */
    fun shown(narrow: Boolean, covers: Boolean = false): Dp = window - when {
        covers -> 0.dp
        narrow -> strip
        else -> pane
    }
}

/** The columns of the list beside the pane or the strip, in dp. */
@Immutable
internal data class LibrarySlideColumns(val count: Int, val start: Float, val cell: Float, val gap: Float) {
    fun x(book: Int): Float = start + (book % count) * (cell + gap)
}

internal fun librarySlideColumns(count: Int, start: Dp, room: Dp, gap: Dp) =
    LibrarySlideColumns(count, start.value, ((room - gap * (count - 1)) / count).value, gap.value)

/** Where a cover is drawn: [x] dp away from where the grid has put it, at [scale] from its upper start corner. */
@Immutable
internal data class LibrarySlidCard(val x: Float = 0f, val scale: Float = 1f, val alpha: Float = 1f)

/** Both sets of columns, and which the grid is laid out in. */
@Immutable
internal data class LibraryDeal(val open: LibrarySlideColumns, val strip: LibrarySlideColumns, val narrow: Boolean) {
    /**
     * The card of [book] with the list [progress] of the way. The first row [travels]: its covers go from their places
     * in one set of columns to those in the other. All others leave here and arrive there, and are only faint shapes
     * while the columns change.
     */
    fun card(book: Int, progress: Float, travels: Boolean): LibrarySlidCard {
        if (progress == if (narrow) 1f else 0f) return LibrarySlidCard()
        val laid = if (narrow) strip else open
        val cell = open.cell + (strip.cell - open.cell) * progress
        return when {
            travels && book < open.count -> {
                val x = open.x(book) + (strip.x(book) - open.x(book)) * progress
                LibrarySlidCard(x - laid.x(book), cell / laid.cell)
            }
            narrow -> {
                val there = pileRamp(progress, SlideTurnBack + Faint, Arrived + book % strip.count * ArriveStep)
                LibrarySlidCard(ArriveFrom * (1f - there), 1f, FaintAlpha + (1f - FaintAlpha) * there)
            }
            else -> LibrarySlidCard(0f, cell / laid.cell, 1f - (1f - FaintAlpha) * pileRamp(progress, LeaveAt, SlideTurn - Faint))
        }
    }

    private companion object {
        const val FaintAlpha = 0.1f
        const val LeaveAt = 0.06f
        const val Arrived = 0.86f
        const val ArriveStep = 0.02f
        const val ArriveFrom = 40f

        /** The rows are faint for so long around the change. */
        const val Faint = 0.1f
    }
}

/** Whether the columns are the strip's from here on. A finger that trembles in the middle doesn't deal them over and over. */
internal fun librarySlideNarrow(narrow: Boolean, progress: Float): Boolean =
    if (narrow) progress > SlideTurnBack else progress > SlideTurn

/** Where the list goes when a finger lets go of it: the way it was thrown, in dp a second, or to the nearer place. */
internal fun librarySlidesToStrip(progress: Float, velocity: Float): Boolean =
    if (abs(velocity) > ThrownAt) velocity < 0f else progress > HalfWay

/**
 * Keeps the first visible book in the first row when the columns change, and brings the list back to exactly where it
 * was when they change back before anybody scrolled.
 */
internal class LibrarySlideAnchor {
    private var before: LibraryScrollPosition? = null

    /** Somebody scrolled: the old place is no longer the way back. */
    fun forget() {
        before = null
    }

    /** The place in the new [columns] for a list that stands at [now]. The covers start after [leading] rows. */
    fun turn(now: LibraryScrollPosition, leading: Int, columns: Int): LibraryScrollPosition {
        val back = before
        before = now
        if (back != null) return back
        val book = (now.index - leading).coerceAtLeast(0)
        return LibraryScrollPosition(leading + book / columns * columns, now.offset)
    }
}

/** Whether the first row still stands at the top of the list at [now], [slack] pixels of it at most gone. */
internal fun libraryFirstRowShows(now: LibraryScrollPosition, leading: Int, slack: Int): Boolean =
    now.index < leading || (now.index == leading && now.offset <= slack)

/** The finger can take the list by its edge: from the pane's side, up to the first covers. */
internal val SlideGripOutside = 20.dp

private const val SlideTurn = 0.55f
private const val SlideTurnBack = 0.45f
private const val HalfWay = 0.5f
private const val ThrownAt = 250f
