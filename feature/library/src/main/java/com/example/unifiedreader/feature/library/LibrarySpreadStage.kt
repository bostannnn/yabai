package com.example.unifiedreader.feature.library

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryView
import com.example.unifiedreader.ui.components.AppCoverPace
import com.example.unifiedreader.ui.components.FlyingCover
import com.example.unifiedreader.ui.components.LocalAppBookPlaces
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving

internal val LocalLibrarySpread = compositionLocalOf<LibrarySpread?> { null }

/**
 * The library whose In progress was opened by its pile's button, so Back goes to the pile again. The app keeps it above
 * its screens: a library's page is gone while a series, a book or another tab is open.
 */
val LocalLibraryOpenedFromPile = staticCompositionLocalOf<MutableState<SourceType?>?> { null }

@Composable
internal fun rememberLibrarySpread(source: SourceType, enabled: Boolean): LibrarySpread? {
    if (!enabled) return null
    val scope = rememberCoroutineScope()
    val places = LocalAppBookPlaces.current
    val spread = remember(source, places) { LibrarySpread(scope, places) }
    DisposableEffect(spread) { onDispose { spread.stop() } }
    return spread
}

@Composable
internal fun rememberSpreadChange(
    spread: LibrarySpread?,
    grid: LazyGridState,
    key: String,
    filters: LibraryFilterState,
    covered: Boolean,
): SpreadChange? {
    if (spread == null) return null
    val leaving = LocalAppScreenLeaving.current
    val change = remember(spread, key) { spread.pending?.takeIf { it.filters == filters } }
    SideEffect {
        spread.grid = grid
        spread.covered = covered
        spread.commit(key, change)
        if (leaving || covered) spread.stop()
    }
    return change
}

@Composable
internal fun librarySpreadCommand(
    spread: LibrarySpread?,
    source: SourceType,
    filters: LibraryFilterState,
    views: Map<LibraryView, Int>,
    count: Int,
    change: SpreadChange?,
    busy: Boolean,
    pick: (LibraryFilterState) -> Unit,
): LibraryPileCommand? {
    if (spread == null) return null
    val shown = filters.libraryView(source) == LibraryView.InProgress
    val command = libraryInProgress(source, filters, views, count) { spread.press(SpreadChange(it, !shown), pick) }
    SpreadBack(source, shown, change, busy, command)
    return command
}

@Composable
private fun SpreadBack(source: SourceType, shown: Boolean, change: SpreadChange?, busy: Boolean, command: LibraryPileCommand?) {
    var openedFromPile by LocalLibraryOpenedFromPile.current ?: rememberSaveable { mutableStateOf<SourceType?>(null) }
    val leaving = LocalAppScreenLeaving.current
    SideEffect {
        if (leaving) return@SideEffect
        if (!shown || openedFromPile != source) openedFromPile = null
        if (shown && change?.out == true) openedFromPile = source
    }
    val searching = LocalHeader.current?.tools?.isSearching == true
    val available = !busy && !searching && !leaving
    BackHandler(enabled = openedFromPile == source && shown && available) { command?.press?.invoke() }
}

@Composable
internal fun LibrarySpreadStage(
    spread: LibrarySpread?,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    pane: LibraryPaneContent?,
    filters: LibraryDockedFilters,
    joinTools: Boolean,
    topInset: Dp,
    modifier: Modifier = Modifier,
    content: @Composable BoxWithConstraintsScope.(LibraryListFrame) -> Unit,
) {
    val landing: @Composable (ReadableItem, Int, Boolean) -> Modifier = { item, rank, _ ->
        spread?.places?.landing(item, rank) ?: Modifier
    }
    Box(modifier.fillMaxSize().spreadStage(spread)) {
        CompositionLocalProvider(
            LocalPileLanding provides (if (spread == null) LocalPileLanding.current else landing),
            LocalLibrarySpread provides spread,
        ) {
            ParallelLibraryBody(pane, filters, joinTools, topInset, content)
        }
        if (spread != null) LibrarySpreadCovers(spread, coverImageUrlProvider, onCoverVisible)
    }
}

/** The folded bar can scroll the grid too. A programmatic fold must leave the flight alone. */
@Composable
private fun Modifier.spreadStage(spread: LibrarySpread?): Modifier {
    if (spread == null) return this
    val drag = remember(spread) {
        object : NestedScrollConnection {
            override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
                if (source == NestedScrollSource.UserInput && spread.active) spread.stop()
                return Offset.Zero
            }
        }
    }
    return nestedScroll(drag).onPlaced { spread.places.stage = it }
}

@Composable
private fun LibrarySpreadCovers(
    spread: LibrarySpread,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    modifier: Modifier = Modifier,
) {
    if (spread.copies.isEmpty()) return
    val overlay = modifier.fillMaxSize().clearAndSetSemantics {}.spreadAtEdge(spread)
    Box(overlay, contentAlignment = AbsoluteAlignment.TopLeft) {
        spread.copies.asReversed().forEach { copy ->
            FlyingCover(copy.path, AppCoverPace.Pile, { spread.progress }, from = { spread.origin(copy) }) { bounds ->
                VisibleResolvedLibraryCover(
                    item = copy.book.item,
                    coverImageUrlProvider = coverImageUrlProvider,
                    onCoverVisible = onCoverVisible,
                    imageVariant = LibraryCoverImageVariant.GridLarge,
                    modifier = bounds,
                    showReadBadge = false,
                )
            }
        }
    }
}

internal fun Modifier.librarySpreadCard(spread: LibrarySpread?, contextKey: String): Modifier =
    if (spread == null) this else graphicsLayer { alpha = spread.cardAlpha(contextKey) }

@Composable
internal fun Modifier.librarySpreadGrid(
    spread: LibrarySpread?,
    contextKey: String,
    items: List<ReadableItem>,
    fold: LibraryFoldState?,
    slide: LibrarySlide?,
): Modifier {
    if (spread == null) return this
    val direction = LocalLayoutDirection.current
    val ids = remember(items) { lazy(LazyThreadSafetyMode.NONE) { items.map(ReadableItem::id) } }
    SideEffect {
        spread.places.direction = direction
        spread.places.ids = ids
        spread.places.fold = fold
        spread.places.slide = slide
        if (slide?.moves == true && spread.active) spread.stop()
    }
    return onGloballyPositioned {
        spread.places.grid = it
        spread.places.laidOut = contextKey
    }
}
