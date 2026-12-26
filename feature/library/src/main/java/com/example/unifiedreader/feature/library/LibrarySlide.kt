package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animate
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.AwaitPointerEventScope
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerId
import androidx.compose.ui.input.pointer.PointerInputChange
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.input.pointer.util.VelocityTracker
import androidx.compose.ui.input.pointer.util.addPointerInputChange
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.AppMotion
import kotlin.math.abs
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.job
import kotlinx.coroutines.launch

/**
 * The library's list on its way over the books beside it: [progress] is 0 beside the open pane and 1 beside the strip.
 * The list is one layer and only pushed. The grid is laid out again once, when [narrow] changes half way.
 *
 * [progress] and [push] change with every frame: read them only in a layer block or while drawing.
 */
@Stable
internal class LibrarySlide(places: LibrarySlidePlaces, strip: Boolean, private val scope: CoroutineScope) {
    var places by mutableStateOf(places)
        internal set

    var progress by mutableFloatStateOf(if (strip) 1f else 0f)
        private set
    private var speed = 0f
    private var travel: Job? = null

    /** The grid's columns are those beside the strip. */
    var narrow by mutableStateOf(strip)
        private set

    /** On the way or under a finger. The grid leaves its own animations out meanwhile. */
    var moves by mutableStateOf(false)
        private set

    /** Both sets of columns, as the grid was laid out last. */
    var deal by mutableStateOf<LibraryDeal?>(null)
        internal set

    /** The first row is at the top of the list, so its covers go along instead of fading. */
    var travels by mutableStateOf(true)
        private set

    /** Counts the times a finger let go, and how fast it was, in ways a second. */
    var throws by mutableIntStateOf(0)
        private set

    /** Asked when the list sets off. */
    internal var firstRowShows: () -> Boolean = { true }

    /** The pane is what is seen, not the strip: it takes the touches. */
    val showsPane: Boolean get() = !narrow

    suspend fun go(strip: Boolean) {
        val goal = if (strip) 1f else 0f
        if (progress != goal) coroutineScope {
            travel = coroutineContext.job
            setOff()
            animate(progress, goal, speed, AppMotion.listSlide()) { value, velocity ->
                // A hard throw would run past its place and come back.
                progress = value.coerceIn(0f, 1f)
                speed = velocity
                turnColumns()
            }
        }
        // Not reached when a finger or the button takes over: then the list is still on its way.
        speed = 0f
        moves = false
    }

    fun grab() {
        travel?.cancel()
        setOff()
    }

    /** Moves the list by [by] dp towards the end edge. */
    fun drag(by: Float) {
        progress = (progress - by / way).coerceIn(0f, 1f)
        turnColumns()
    }

    /** Lets go at [velocity] dp a second and says whether the list goes to the strip. */
    fun letGo(velocity: Float): Boolean {
        speed = (-velocity / way).coerceIn(-MostSpeed, MostSpeed)
        throws++
        return librarySlidesToStrip(progress, velocity)
    }

    private val way: Float get() = (places.pane - places.strip).value

    private fun setOff() {
        if (!moves) travels = firstRowShows()
        moves = true
    }

    private fun turnColumns() {
        val next = librarySlideNarrow(narrow, progress)
        if (next == narrow) return
        narrow = next
        val from = LibraryPerfLog.startNanos()
        scope.launch {
            // The frame that lays the new rows out, and the one after it.
            repeat(2) { withFrameNanos { } }
            LibraryPerfLog.logSince("columns for the ${if (next) "strip" else "pane"}, two frames", from)
        }
    }

    private companion object {
        const val MostSpeed = 9f
    }
}

/** The slide of a window, which stands at [strip]: a change sends the list there. */
@Composable
internal fun rememberLibrarySlide(places: LibrarySlidePlaces, strip: Boolean): LibrarySlide {
    val scope = rememberCoroutineScope()
    val slide = remember { LibrarySlide(places, strip, scope) }
    SideEffect { slide.places = places }
    LaunchedEffect(slide, strip, slide.throws) { slide.go(strip) }
    return slide
}

/**
 * Tells the slide how the [grid] is laid out, before it is, and keeps its first visible book the first one when the
 * columns change. The covers start after [leading] rows; [contextKey] names what the list shows.
 */
@Composable
internal fun LibrarySlideRows(slide: LibrarySlide, deal: LibraryDeal, grid: LazyGridState, leading: Int, contextKey: String) {
    val slack = with(LocalDensity.current) { FirstRowSlack.roundToPx() }
    val anchor = remember(grid, contextKey) { LibrarySlideAnchor() }
    val laid = remember(grid) { booleanArrayOf(deal.narrow) }
    SideEffect {
        slide.firstRowShows = { libraryFirstRowShows(grid.position(), leading, slack) }
        slide.deal = deal
        if (laid[0] != deal.narrow) {
            laid[0] = deal.narrow
            if (!slide.travels) {
                val to = anchor.turn(grid.position(), leading, if (deal.narrow) deal.strip.count else deal.open.count)
                grid.requestScrollToItem(to.index, to.offset)
            }
        }
    }
    LaunchedEffect(grid, anchor) {
        snapshotFlow { grid.isScrollInProgress }.collect { scrolls -> if (scrolls) anchor.forget() }
    }
}

private fun LazyGridState.position() = LibraryScrollPosition(firstVisibleItemIndex, firstVisibleItemScrollOffset)

/** The list, pushed as one layer. Its place without the push is beside the strip. */
@Composable
internal fun Modifier.librarySlidWith(slide: LibrarySlide): Modifier = pushed(slide, 1f)

/** Something in the list that keeps its place in the window while the list goes, at the window's end edge. */
@Composable
internal fun Modifier.librarySlideStays(slide: LibrarySlide?): Modifier = if (slide == null) this else pushed(slide, -1f)

@Composable
private fun Modifier.pushed(slide: LibrarySlide, way: Float): Modifier {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) way else -way
    return graphicsLayer { translationX = toEnd * slide.places.push(slide.progress).toPx() }
}

/** The card of [book] on its way from its place in one set of columns to that in the other. */
@Composable
internal fun Modifier.librarySlideCard(slide: LibrarySlide?, book: Int): Modifier {
    if (slide == null) return this
    val ltr = LocalLayoutDirection.current == LayoutDirection.Ltr
    return graphicsLayer {
        val card = slide.deal?.card(book, slide.progress, slide.travels) ?: return@graphicsLayer
        translationX = (if (ltr) card.x else -card.x).dp.toPx()
        scaleX = card.scale
        scaleY = card.scale
        alpha = card.alpha
        transformOrigin = TransformOrigin(if (ltr) 0f else 1f, 0f)
        compositingStrategy = CompositingStrategy.ModulateAlpha
    }
}

/** A row as wide as the list: its middle stays in the middle of what the window shows of the list. */
@Composable
internal fun Modifier.librarySlideRow(slide: LibrarySlide?): Modifier {
    if (slide == null) return this
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    return graphicsLayer {
        val places = slide.places
        val seen = places.window - places.edge(slide.progress)
        translationX = toEnd * ((seen - places.shown(slide.deal?.narrow ?: slide.narrow)) / 2).toPx()
    }
}

/**
 * A finger takes the list by its edge and pushes it either way; from the strip, anywhere on it. It sits on what
 * stands still, and sees the touches before the covers do, so a pile that is swiped sideways has them only elsewhere.
 */
@Composable
internal fun Modifier.librarySlideDrag(slide: LibrarySlide, enabled: Boolean, onLetGo: (strip: Boolean) -> Unit): Modifier {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    val letGo by rememberUpdatedState(onLetGo)
    if (!enabled) return this
    return pointerInput(slide, toEnd) {
        awaitEachGesture {
            val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            val x = (if (toEnd > 0f) down.position.x else size.width - down.position.x).toDp()
            val edge = slide.places.edge(slide.progress)
            val from = if (slide.showsPane) edge - SlideGripOutside else 0.dp
            if (x < from || x > edge + AppLayout.inset) return@awaitEachGesture
            val first = awaitSidewaysSlop(down.id) ?: return@awaitEachGesture
            val speed = VelocityTracker().apply { addPointerInputChange(down) }
            slide.grab()
            var velocity = 0f
            try {
                var change: PointerInputChange? = first
                while (change != null) {
                    speed.addPointerInputChange(change)
                    slide.drag(dp(change.positionChange().x * toEnd))
                    change.consume()
                    change = awaitPointerEvent(PointerEventPass.Initial).changes.firstOrNull { it.id == down.id && it.pressed }
                }
                velocity = dp(speed.calculateVelocity().x * toEnd)
            } finally {
                // Also when the touch is taken away: the list never stays between its places.
                letGo(slide.letGo(velocity))
            }
        }
    }
}

private fun Density.dp(pixels: Float): Float = pixels / density

/** The change in which the finger has gone sideways far enough to mean it; null when it goes up or down, or away. */
private suspend fun AwaitPointerEventScope.awaitSidewaysSlop(id: PointerId): PointerInputChange? {
    var way = Offset.Zero
    while (true) {
        val change = awaitPointerEvent(PointerEventPass.Initial).changes.firstOrNull { it.id == id } ?: return null
        if (!change.pressed || change.isConsumed) return null
        way += change.positionChange()
        if (abs(way.y) > viewConfiguration.touchSlop && abs(way.y) > abs(way.x)) return null
        if (abs(way.x) > viewConfiguration.touchSlop) return change
    }
}

/** With no more than this of the first row gone, its covers still go along. */
private val FirstRowSlack = 40.dp
