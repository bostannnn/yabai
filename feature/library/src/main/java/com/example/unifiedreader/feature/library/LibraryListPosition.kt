package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animate
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.job
import kotlinx.coroutines.launch

/**
 * Where the edge of the library's list stands, and its way from one width to another. All pages of the library share
 * it, so the edge stays where it is from a series to its library and from one library to the next.
 *
 * [x] changes with every frame of the way: read it only in a layer block or while drawing.
 */
@Stable
internal class LibraryListPosition(width: LibraryWidth, beside: LibraryWidth, private val scope: CoroutineScope) {
    /** Where the reader wants the list. */
    var width by mutableStateOf(width)
        private set

    /** The last width with the rail. */
    var beside by mutableStateOf(beside)
        private set

    /** Where the list rests, and between which two widths it goes. */
    private var rests by mutableStateOf(width)
    var span by mutableStateOf(LibrarySpan(width, width))
        private set
    private var way by mutableStateOf<Dp?>(null)
    private var speed = 0f
    private var travel: Job? = null

    /**
     * The columns have changed on this way. The grid leaves its own animations out meanwhile. It changes together with
     * [span] and after the list has stopped: every card reads it, and none has time for that when the list sets off.
     */
    var moves by mutableStateOf(false)
        private set
    private var onTheWay = false

    /** The first row is at the top of the list, so its covers go along instead of fading. */
    var travels by mutableStateOf(true)
        private set

    /** Counts the times a finger let go. */
    var throws by mutableIntStateOf(0)
        private set

    /** The page on screen: its places, and whether no books lie beside its list. */
    var page: LibraryListPlace? = null

    /** Asked when the list sets off. */
    var firstRowShows: () -> Boolean = { true }

    fun x(places: LibrarySlidePlaces): Dp = way ?: places.edge(rests)

    fun choose(width: LibraryWidth, uncovered: Boolean = false) {
        this.width = width
        if (width != LibraryWidth.Full) beside = width
        // A return from Rail travels with the sheet cover. Avoid a second slide underneath it.
        if (uncovered) {
            travel?.cancel()
            land(width)
        }
    }

    suspend fun go(goal: LibraryWidth) {
        val places = page?.places ?: return land(goal)
        val bare = page?.isBare == true
        if (bare && x(places) > 0.dp) {
            if (goal != LibraryWidth.Full) return land(goal)
            // A tap starts at the visible edge even when the saved width is Pane or Strip.
            land(LibraryWidth.Rail)
        }
        val seen = if (bare) minOf(goal, LibraryWidth.Rail) else goal
        slide(places, seen)
        // The books came back on the way: the list goes on to them. Otherwise nobody sees it go.
        if (seen != goal && page?.isBare != true) slide(places, goal)
        land(goal)
    }

    private suspend fun slide(places: LibrarySlidePlaces, goal: LibraryWidth) {
        val end = places.edge(goal)
        val start = x(places)
        if (start == end) return
        coroutineScope {
            travel = coroutineContext.job
            way = start
            setOff()
            if (goal != span.laid) span = LibrarySpan(span.laid, goal)
            animate(start.value, end.value, speed, AppMotion.listSlide(Landed)) { value, velocity ->
                // A hard throw would run past its place and come back.
                way = (if (end > start) value.coerceAtMost(end.value) else value.coerceAtLeast(end.value)).dp
                speed = velocity
                turnColumns(places)
            }
        }
    }

    /** Not reached when a finger or the button takes over: then the list is still on its way. */
    private fun land(at: LibraryWidth) {
        rests = at
        way = null
        span = LibrarySpan(at, at)
        speed = 0f
        onTheWay = false
        moves = false
    }

    fun grab() {
        val page = page ?: return
        travel?.cancel()
        val x = x(page.places)
        way = x
        if (page.isBare && x > 0.dp) {
            way = 0.dp
            span = LibrarySpan(LibraryWidth.Rail, LibraryWidth.Rail)
        }
        setOff()
    }

    /** Moves the list by [by] towards the end edge. */
    fun drag(by: Dp) {
        val page = page ?: return
        val reach = page.reach
        way = (x(page.places) + by).coerceIn(page.places.edge(reach.first()), page.places.edge(reach.last()))
        turnColumns(page.places)
    }

    /** Lets go at [velocity] dp a second and says where the list goes. */
    fun letGo(velocity: Float): LibraryWidth {
        val page = page ?: return width
        speed = velocity.coerceIn(-MostSpeed, MostSpeed)
        throws++
        return librarySettles(page.places, x(page.places), velocity, page.reach)
    }

    private fun setOff() {
        if (!onTheWay) travels = firstRowShows()
        onTheWay = true
    }

    private fun turnColumns(places: LibrarySlidePlaces) {
        val next = span.at(places, x(places), page?.reach ?: places.reach(bare = false))
        if (next == span) return
        val turns = next.laid != span.laid
        span = next
        if (!turns) return
        moves = true
        val from = LibraryPerfLog.startNanos()
        scope.launch {
            // The frame that lays the new rows out, and the one after it.
            repeat(2) { withFrameNanos { } }
            LibraryPerfLog.logSince("columns for ${next.laid}, two frames", from)
        }
    }

    private companion object {
        const val MostSpeed = 2_600f

        /** In dp: less than a pixel. */
        const val Landed = 0.2f
    }
}

/** The rail comes back. A page without books beside its list leaves the other widths as they were. */
internal fun LibraryListPosition.showRail() = choose(beside)

/** On a hosted page Back first restores the last width with navigation, then returns to Lists. */
internal val LibraryListPosition.backFromFull: (() -> Unit)?
    get() = if (width == LibraryWidth.Full) this::showRail else null

/** What the position knows of the page on screen. */
internal class LibraryListPlace(val places: LibrarySlidePlaces, val isBare: Boolean, val reach: List<LibraryWidth>)

/** The library's position. With a [store] the width is the one of the last time, and is kept for the next. */
@Composable
internal fun rememberLibraryListPosition(store: LibraryWidthStore?): LibraryListPosition {
    val scope = rememberCoroutineScope()
    val position = remember(store) {
        LibraryListPosition(store?.width ?: LibraryWidth.Pane, store?.beside ?: LibraryWidth.Pane, scope)
    }
    LaunchedEffect(position, position.width, position.throws) { position.go(position.width) }
    LaunchedEffect(position, position.width, position.beside) {
        store?.width = position.width
        store?.beside = position.beside
    }
    return position
}
