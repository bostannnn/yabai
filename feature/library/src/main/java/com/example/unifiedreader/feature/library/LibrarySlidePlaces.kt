package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.pileRamp
import kotlin.math.abs

/*
 * Where the library's list and its covers are while its edge goes from one width to another. Plain numbers, counted from
 * the start edge of the page, which is the end edge of the rail: over the rail they are negative. What lies between two
 * places is drawn, never laid out.
 */

/**
 * The places of the list's edge on a page [window] wide, with a [rail] before it that the list can go over. A system bar
 * or a cutout beyond the rail takes [inset]: only the list's paper goes on under that, never what lies on it.
 */
@Immutable
internal data class LibrarySlidePlaces(
    val window: Dp,
    val pane: Dp,
    val strip: Dp = LibraryStrip,
    val rail: Dp = 0.dp,
    val inset: Dp = 0.dp,
) {
    /** The list is laid out as wide as it can get and pushed, so in the other places its end hangs out of the window. */
    val widest: Dp get() = window + rail

    fun edge(width: LibraryWidth): Dp = when (width) {
        LibraryWidth.Full -> -rail
        LibraryWidth.Rail -> 0.dp
        LibraryWidth.Strip -> strip
        LibraryWidth.Pane -> pane
    }

    /** The edge of a list at [x] that has gone [cover] of the way over the books. Over the rail there are none. */
    fun edge(x: Dp, cover: Float): Dp = if (x > 0.dp) x * (1f - cover) else x

    /** How much of a list at [width] is in the window. */
    fun shown(width: LibraryWidth): Dp = window - edge(width)

    /** From the open pane (0) to the strip (1), for the pile that gets small on the way. */
    fun toStrip(x: Dp): Float = ((pane - x) / (pane - strip)).coerceIn(0f, 1f)

    /** How far the list has gone over the rail, from 0 to 1. */
    fun overRail(x: Dp): Float = if (rail > 0.dp) (-x / rail).coerceIn(0f, 1f) else 0f

    /** How far the middle of what the window shows of the list lies before its middle beside the open pane. */
    fun middleShift(edge: Dp): Dp = (pane - edge) / 2

    /** The widths a finger can bring the list to. On a [bare] page no books lie beside it. */
    fun reach(bare: Boolean, returning: Boolean = false): List<LibraryWidth> = LibraryWidth.entries.filter { width ->
        when (width) {
            LibraryWidth.Full -> rail > 0.dp
            LibraryWidth.Rail -> true
            LibraryWidth.Strip -> !bare
            LibraryWidth.Pane -> !bare || returning
        }
    }
}

/** The columns of the list at one width, in dp from the list's own edge. */
@Immutable
internal data class LibrarySlideColumns(val count: Int, val start: Float, val cell: Float, val gap: Float) {
    fun x(book: Int): Float = start + (book % count) * (cell + gap)
}

internal fun librarySlideColumns(count: Int, start: Dp, room: Dp, gap: Dp) =
    LibrarySlideColumns(count, start.value, ((room - gap * (count - 1)) / count).value, gap.value)

/** Where a cover is drawn: [x] dp away from where the grid has put it, at [scale] from its upper start corner. */
@Immutable
internal data class LibrarySlidCard(val x: Float = 0f, val scale: Float = 1f, val alpha: Float = 1f)

/** The columns of the two widths the list goes between, the [tight] one and the [wide] one, and which of them the grid has. */
@Immutable
internal data class LibraryDeal(val tight: LibrarySlideColumns, val wide: LibrarySlideColumns, val isWide: Boolean) {
    /**
     * The card of [book] with the list [progress] of the way to the wide place. The first row [travels]: its covers go
     * from their places in one set of columns to those in the other. All others leave here and arrive there, and are only
     * faint shapes while the columns change.
     */
    fun card(book: Int, progress: Float, travels: Boolean): LibrarySlidCard {
        if (progress == if (isWide) 1f else 0f) return LibrarySlidCard()
        val laid = if (isWide) wide else tight
        val cell = tight.cell + (wide.cell - tight.cell) * progress
        return when {
            travels && book < tight.count -> {
                val x = tight.x(book) + (wide.x(book) - tight.x(book)) * progress
                LibrarySlidCard(x - laid.x(book), cell / laid.cell)
            }
            isWide -> {
                val there = pileRamp(progress, SlideTurnBack + Faint, Arrived + book % wide.count * ArriveStep)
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

/** The list goes from one of two neighbouring widths to the other. The grid has the columns of [laid]. */
@Immutable
internal data class LibrarySpan(val laid: LibraryWidth, val other: LibraryWidth) {
    val wide: LibraryWidth get() = minOf(laid, other)
    val tight: LibraryWidth get() = maxOf(laid, other)

    /** How far a list at [x] is from the tight place to the wide one. */
    fun progress(places: LibrarySlidePlaces, x: Dp): Float {
        val way = places.edge(tight) - places.edge(wide)
        return if (way > 0.dp) ((places.edge(tight) - x) / way).coerceIn(0f, 1f) else if (laid == wide) 1f else 0f
    }

    /**
     * The span for a list at [x], with the columns of the other place from a little past the middle on: a finger that
     * trembles there doesn't deal them over and over. Beyond the place it has, the list goes on to the [next] one.
     */
    fun at(places: LibrarySlidePlaces, x: Dp, next: List<LibraryWidth>): LibrarySpan {
        val here = places.edge(laid)
        val towards = if (x < here) next.lastOrNull { it < laid } else next.firstOrNull { it > laid }
        // On the way to a place further off the columns change once, not at every place between.
        val goal = other.takeIf { it != laid && (it < laid) == (x < here) } ?: towards
        return when {
            x == here || goal == null -> this
            abs((x - here) / (places.edge(goal) - here)) > SlideTurn -> LibrarySpan(laid = goal, other = laid)
            else -> LibrarySpan(laid, goal)
        }
    }
}

/** Where a list at [x] goes when a finger lets go of it: on the way it was thrown, in dp a second, or to the nearest place. */
internal fun librarySettles(places: LibrarySlidePlaces, x: Dp, velocity: Float, reach: List<LibraryWidth>): LibraryWidth {
    val thrown = when {
        velocity < -ThrownAt -> reach.lastOrNull { places.edge(it) <= x }
        velocity > ThrownAt -> reach.firstOrNull { places.edge(it) >= x }
        else -> null
    }
    return thrown ?: reach.minBy { abs((places.edge(it) - x).value) }
}

/**
 * Keeps the first visible book in the first row through all widths until somebody scrolls, and brings the list back to
 * exactly where it was in every width it has been to since then.
 */
internal class LibrarySlideAnchor {
    private var first: LibraryScrollPosition? = null
    private val places = mutableMapOf<LibraryWidth, LibraryScrollPosition>()

    /** Somebody scrolled, or the columns are others: the old places are no longer the way back. */
    fun forget() {
        first = null
        places.clear()
    }

    /**
     * The place at the width [to], with so many [columns] there, for a list that stands at [now] with the width [from].
     * The covers start after [leading] rows.
     */
    fun turn(now: LibraryScrollPosition, from: LibraryWidth, to: LibraryWidth, leading: Int, columns: Int): LibraryScrollPosition {
        val start = first ?: now.also { first = it }
        // Where it could go no further than the end of the list, it stands somewhere else than it was sent.
        places.getOrPut(from) { now }
        return places.getOrPut(to) {
            val book = (start.index - leading).coerceAtLeast(0)
            LibraryScrollPosition(leading + book / columns * columns, start.offset)
        }
    }
}

/** Whether the first row still stands at the top of the list at [now], [slack] pixels of it at most gone. */
internal fun libraryFirstRowShows(now: LibraryScrollPosition, leading: Int, slack: Int): Boolean =
    now.index < leading || (now.index == leading && now.offset <= slack)

/** The finger can take the list by its edge: from the pane's side, up to the first covers. */
internal val SlideGripOutside = 20.dp

private const val SlideTurn = 0.55f
private const val SlideTurnBack = 0.45f
private const val ThrownAt = 250f
