package com.example.unifiedreader.feature.library

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.clearAndSetSemantics
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.ui.components.AppCoverPace
import com.example.unifiedreader.ui.components.FlyingCover
import com.example.unifiedreader.ui.components.LocalAppBookPlaces
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving

internal val LocalLibrarySpread = compositionLocalOf<LibrarySpread?> { null }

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
    start: LibraryScrollPosition,
): SpreadChange? {
    if (spread == null) return null
    val leaving = LocalAppScreenLeaving.current
    val change = remember(spread, key) { spread.pending?.takeIf { it.filters == filters } }
    SideEffect {
        spread.grid = grid
        spread.covered = covered
        spread.commit(key, change, start)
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
    busy: Boolean,
    pick: (LibraryFilterState) -> Unit,
): LibraryPileCommand? {
    if (spread == null) return null
    val back = LocalLibraryPileReturn.current ?: rememberLibraryPileReturn()
    SpreadBack(spread, back.before(source, filters), shown = filters.showsInProgress(source), busy, pick)
    return libraryInProgress(source, filters, views, count) {
        back.opened(source, filters)
        spread.press(SpreadChange(it, out = true), pick)
    }
}

/** Back from In progress to where the pile's button was pressed, from the press on. */
@Composable
private fun SpreadBack(
    spread: LibrarySpread,
    from: LibraryFilterState?,
    shown: Boolean,
    busy: Boolean,
    pick: (LibraryFilterState) -> Unit,
) {
    val searching = LocalHeader.current?.tools?.isSearching == true
    val available = !busy && !searching && !LocalAppScreenLeaving.current
    BackHandler(enabled = from != null && (shown || spread.opening) && available) {
        when {
            from == null -> Unit
            !spread.opening -> spread.press(SpreadChange(from, out = false), pick)
            spread.callOff() -> pick(from)
        }
    }
}

@Composable
internal fun LibrarySpreadStage(
    spread: LibrarySpread?,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    pane: LibraryPaneContent?,
    cover: LibrarySheetCover?,
    beside: Boolean,
    picking: Boolean,
    joinTools: Boolean,
    ofSeries: Boolean,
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
            ParallelLibraryBody(pane, cover, beside, picking, joinTools, ofSeries, content)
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
    if (spread == null) this else {
        graphicsLayer { alpha = spread.cardAlpha(contextKey) }.touchedOnceShown { spread.cardAlpha(contextKey) }
    }

@Composable
internal fun Modifier.librarySpreadGrid(
    spread: LibrarySpread?,
    contextKey: String,
    items: List<ReadableItem>,
    page: LibraryFoldPage?,
    slide: LibrarySlide?,
): Modifier {
    if (spread == null) return this
    val direction = LocalLayoutDirection.current
    val density = LocalDensity.current
    SideEffect {
        spread.places.density = density
        spread.places.sheet = page?.sheet ?: slide?.sheet
        spread.places.direction = direction
        spread.places.items = items
        spread.places.fold = page?.fold
        spread.places.slide = slide
        if (slide?.moves == true && spread.active) spread.stop()
    }
    return onGloballyPositioned {
        spread.places.grid = it
        spread.places.laidOut = contextKey
    }
}
