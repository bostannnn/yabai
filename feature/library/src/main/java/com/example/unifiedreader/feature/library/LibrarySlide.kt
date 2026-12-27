package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.pileRamp

/**
 * The library's list as one page draws it: as wide as the window and pushed to where [position] has its edge. The grid is
 * laid out again once on the way between two widths. From the pane or the strip its [cover] takes it over the books, with
 * other rows, which are laid out for that place from the start.
 *
 * [x] and [edge] change with every frame: read them only in a layer block or while drawing.
 */
@Stable
internal class LibrarySlide(
    places: LibrarySlidePlaces,
    val position: LibraryListPosition,
    val cover: LibrarySheetCover,
) {
    var places by mutableStateOf(places)
        internal set

    val x: Dp get() = position.x(places)

    /** Where the list begins now. */
    val edge: Dp get() = places.edge(x, cover.share)
    val sheet = LibraryListSheet(cover, 0.dp) { Offset(this@LibrarySlide.x.coerceAtLeast(0.dp).toPx(), 0f) }

    /** The sheet's round corner, from the page's start and top. Over the rail it leaves the window at the side: the top stays. */
    fun sheetCorner(density: Density): Offset = with(density) { Offset((edge - LibraryListRadius * overRail).toPx(), 0f) }

    /** From the open pane to the strip. */
    val toStrip: Float get() = places.toStrip(x)
    val overRail: Float get() = places.overRail(x)

    /** The widths the grid goes between. Without books beside it, or with its sheet over them, those are only the widest two. */
    val span: LibrarySpan
        get() = position.span.let { span ->
            if (cover.covers) LibrarySpan(minOf(span.laid, LibraryWidth.Rail), minOf(span.other, LibraryWidth.Rail)) else span
        }
    val laid: LibraryWidth by derivedStateOf { span.laid }
    val moves: Boolean get() = position.moves

    /** Nothing of the books beside the list is seen. */
    val hidesBooks: Boolean by derivedStateOf { cover.isThere || x <= 0.dp }

    /** How much of the band behind the clock has the list's colour: the book's own has nowhere else to show then. */
    val clockBand: Float get() = pileRamp(overRail, BandComes, BandThere)

    /** The list fills the window, and the clock stands on its colour. */
    val fillsWindow: Boolean by derivedStateOf { overRail > ClockTurns }

    /** The columns at every width, and the width the grid was laid out for last. */
    var columns by mutableStateOf<Map<LibraryWidth, LibrarySlideColumns>>(emptyMap())
        internal set
    var dealt by mutableStateOf<LibraryWidth?>(null)
        internal set
    val deal: LibraryDeal? by derivedStateOf {
        val between = span
        val tight = columns[between.tight]
        val wide = columns[between.wide]
        if (tight == null || wide == null || dealt != between.laid) null else LibraryDeal(tight, wide, isWide = dealt == between.wide)
    }

    private companion object {
        const val ClockTurns = 0.5f
        const val BandComes = 0.3f
        const val BandThere = 0.7f
    }
}

/** The list of one page. It tells the shared [position] what the page's places are. */
@Composable
internal fun rememberLibrarySlide(
    places: LibrarySlidePlaces,
    position: LibraryListPosition,
    cover: LibrarySheetCover,
    reach: List<LibraryWidth> = places.reach(cover.covers),
): LibrarySlide {
    val slide = remember(position, cover) { LibrarySlide(places, position, cover) }
    val leaving = LocalAppScreenLeaving.current
    SideEffect {
        slide.places = places
        if (!leaving) position.page = LibraryListPlace(places, cover.covers, reach)
    }
    return slide
}

/**
 * Tells the slide how the [grid] is laid out, before it is, and keeps its first visible book the first one when the
 * columns change. The covers start after [leading] rows; [contextKey] names what the list shows.
 */
@Composable
internal fun LibrarySlideRows(
    slide: LibrarySlide,
    columns: Map<LibraryWidth, LibrarySlideColumns>,
    grid: LazyGridState,
    leading: Int,
    contextKey: String,
) {
    val slack = with(LocalDensity.current) { FirstRowSlack.roundToPx() }
    val anchor = remember(grid, contextKey) { LibrarySlideAnchor() }
    val laid = slide.laid
    val last = remember(grid) { arrayOf(laid) }
    SideEffect {
        slide.position.firstRowShows = { libraryFirstRowShows(grid.position(), leading, slack) }
        slide.columns = columns
        slide.dealt = laid
        if (last[0] != laid) {
            last[0] = laid
            if (slide.moves && !slide.position.travels) {
                val to = anchor.turn(grid.position(), leading, columns.getValue(laid).count)
                grid.requestScrollToItem(to.index, to.offset)
            }
        }
    }
    LaunchedEffect(grid, anchor) {
        snapshotFlow { grid.isScrollInProgress }.collect { scrolls -> if (scrolls) anchor.forget() }
    }
}

private fun LazyGridState.position() = LibraryScrollPosition(firstVisibleItemIndex, firstVisibleItemScrollOffset)

/** The list, pushed as one layer. Its place without the push is over the books and the rail. */
@Composable
internal fun Modifier.librarySlidWith(slide: LibrarySlide): Modifier = pushed(slide, 1f)

/** Something in the list that keeps its place in the window while the list goes, at the window's end edge. */
@Composable
internal fun Modifier.librarySlideStays(slide: LibrarySlide?): Modifier = if (slide == null) this else pushed(slide, -1f)

@Composable
private fun Modifier.pushed(slide: LibrarySlide, way: Float): Modifier {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) way else -way
    return graphicsLayer { translationX = toEnd * (slide.edge + slide.places.rail).toPx() }
}

/** The card of [book] on its way from its place in one set of columns to that in the other. */
@Composable
internal fun Modifier.librarySlideCard(slide: LibrarySlide?, book: Int): Modifier {
    if (slide == null) return this
    val ltr = LocalLayoutDirection.current == LayoutDirection.Ltr
    return graphicsLayer {
        val deal = slide.deal
        val progress = slide.span.progress(slide.places, slide.x)
        val card = deal?.card(book, progress, slide.position.travels) ?: LibrarySlidCard()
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
        translationX = toEnd * ((places.window - slide.edge - places.shown(slide.laid)) / 2).toPx()
    }
}

/** With no more than this of the first row gone, its covers still go along. */
private val FirstRowSlack = 40.dp
