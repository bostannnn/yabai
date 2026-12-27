package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animate
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentWidth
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
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.job
import kotlinx.coroutines.launch

/**
 * The library's list on its way over the books beside it: [progress] is 0 beside the open pane and 1 beside the strip.
 * The list is one layer and only pushed. The grid is laid out again once, when [narrow] changes half way. From either
 * place its [cover] takes it over the books, with other rows, which are laid out for that place from the start.
 *
 * [progress] and [edge] change with every frame: read them only in a layer block or while drawing.
 */
@Stable
internal class LibrarySlide(
    places: LibrarySlidePlaces,
    strip: Boolean,
    private val scope: CoroutineScope,
    val cover: LibrarySheetCover = LibrarySheetCover(covers = false),
) {
    var places by mutableStateOf(places)
        internal set

    var progress by mutableFloatStateOf(if (strip) 1f else 0f)
        private set
    private var speed = 0f
    private var travel: Job? = null

    /** The grid's columns are those beside the strip. */
    var narrow by mutableStateOf(strip)
        private set

    /**
     * The columns have changed on this way. The grid leaves its own animations out meanwhile. It changes together with
     * [narrow] and after the list has stopped: every card reads it, and none has time for that when the list sets off.
     */
    var moves by mutableStateOf(false)
        private set
    private var onTheWay = false

    /** Where the list begins now. */
    val edge: Dp get() = places.edge(progress, cover.share)
    val sheet = LibraryListSheet(cover, 0.dp) { Offset(this@LibrarySlide.places.edge(progress).toPx(), 0f) }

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
        onTheWay = false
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
        if (!onTheWay) travels = firstRowShows()
        onTheWay = true
    }

    private fun turnColumns() {
        val next = librarySlideNarrow(narrow, progress)
        if (next == narrow) return
        narrow = next
        moves = true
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
internal fun rememberLibrarySlide(places: LibrarySlidePlaces, strip: Boolean, cover: LibrarySheetCover?): LibrarySlide {
    val scope = rememberCoroutineScope()
    val slide = remember(cover) { LibrarySlide(places, strip, scope, cover ?: LibrarySheetCover(covers = false)) }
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

/** The list, pushed as one layer. Its place without the push is over the books. */
@Composable
internal fun Modifier.librarySlidWith(slide: LibrarySlide): Modifier = pushed(slide, 1f)

/** Something in the list that keeps its place in the window while the list goes, at the window's end edge. */
@Composable
internal fun Modifier.librarySlideStays(slide: LibrarySlide?): Modifier = if (slide == null) this else pushed(slide, -1f)

@Composable
private fun Modifier.pushed(slide: LibrarySlide, way: Float): Modifier {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) way else -way
    return graphicsLayer { translationX = toEnd * slide.edge.toPx() }
}

/** The card of [book] on its way from its place in one set of columns to that in the other. */
@Composable
internal fun Modifier.librarySlideCard(slide: LibrarySlide?, book: Int): Modifier {
    if (slide == null) return this
    val ltr = LocalLayoutDirection.current == LayoutDirection.Ltr
    return graphicsLayer {
        val deal = slide.deal
        val progress = slide.progress
        val travels = slide.travels
        val card = deal?.takeUnless { slide.cover.covers }?.card(book, progress, travels) ?: LibrarySlidCard()
        translationX = (if (ltr) card.x else -card.x).dp.toPx()
        scaleX = card.scale
        scaleY = card.scale
        alpha = card.alpha
        transformOrigin = if (deal == null) TransformOrigin.Center else TransformOrigin(if (ltr) 0f else 1f, 0f)
        compositingStrategy = if (deal == null) CompositingStrategy.Auto else CompositingStrategy.ModulateAlpha
    }
}

/** A row as wide as the list: its middle stays in the middle of what the window shows of the list. */
@Composable
internal fun Modifier.librarySlideRow(slide: LibrarySlide?): Modifier {
    if (slide == null) return this
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    return graphicsLayer {
        val places = slide.places
        val seen = places.window - slide.edge
        translationX = toEnd * ((seen - places.shown(slide.deal?.narrow ?: slide.narrow, slide.cover.covers)) / 2).toPx()
    }
}

@Composable
internal fun LendListSlide(slide: LibrarySlide) {
    LendWhileShown((LocalHeader.current ?: return)::listSlide, slide)
}

/**
 * What lies over the foot of the library, a bar or a message: in the middle of the list and never on the books beside it.
 * It is as wide as the list beside the open pane all the time, and moves with the list's middle while that slides.
 */
@Composable
fun Modifier.overLibraryList(): Modifier {
    val slide = LocalHeader.current?.listSlide ?: return this
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    return fillMaxWidth().wrapContentWidth(Alignment.End).width(slide.places.shown(narrow = false))
        .graphicsLayer { translationX = -toEnd * slide.places.middleShift(slide.edge).toPx() }
}

/** With no more than this of the first row gone, its covers still go along. */
private val FirstRowSlack = 40.dp
