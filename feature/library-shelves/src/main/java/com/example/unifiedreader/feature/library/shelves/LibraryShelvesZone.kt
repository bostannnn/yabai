package com.example.unifiedreader.feature.library.shelves

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.LibraryGridMetrics
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.LocalLibraryCoverGeneration
import com.example.unifiedreader.feature.library.LoopReadingCard
import com.example.unifiedreader.feature.library.LocalLibraryReadingPane

/**
 * The library home's top: the reading card for the book read last, and the shelves as tabs over
 * a strip of covers. The separate landscape pane wraps the same strip into rows.
 */
@Composable
fun LibraryShelvesZone(
    browseContextKey: String = "library-shelves",
    state: LibraryShelvesState,
    gridMetrics: LibraryGridMetrics = LibraryGridMetrics(),
    itemActionContext: LibraryItemActionContext = LibraryItemActionContext(),
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    coverPrefetchKeyProvider: (ReadableItem, LibraryCoverImageVariant) -> String? = coverImageUrlProvider,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onItemSelected: (ReadableItem) -> Unit,
    onBrowseShelf: (LibraryShelfBrowserKind) -> Unit = {},
    // How long the reading card's book has left at the reader's pace; null when unknown.
    readingTimeLeftMillis: (ReadableItem, ItemProgressSummary) -> Long? = { _, _ -> null },
    modifier: Modifier = Modifier,
    selection: LibraryShelfBrowserViewState = rememberLibraryShelfBrowserViewState(browseContextKey),
) {
    if (!state.hasContent) return

    val reading = state.continueReading.firstOrNull()
    // A reading order under way can take the card: its next book instead of the one read last.
    val orderCard = itemActionContext.readingOrderCard
    val item = orderCard?.item ?: reading?.item
    val progress = if (orderCard != null) orderCard.progress else reading?.progress
    val cardItemId = item?.id
    val timeLeftMillis = remember(item, progress, readingTimeLeftMillis) {
        if (item != null && progress != null) readingTimeLeftMillis(item, progress) else null
    }
    val tabs = remember(state) { libraryShelfTabCounts(state) }
    val selectedTab = selection.homeTab(tabs)
    ShelfPrefetch(browseContextKey, state, gridMetrics, coverPrefetchKeyProvider, onCoverVisible)
    BoxWithConstraints(modifier = modifier.fillMaxWidth()) {
        val pane = LocalLibraryReadingPane.current
        val spacing = gridMetrics.shelfSpacing(pane)
        val width = shelfCoverWidth(maxWidth, spacing, pane)
        val covers = ShelfCoverLayout(width, gridMetrics.coverImageVariant, compact = pane)
        Column(verticalArrangement = Arrangement.spacedBy(StackedSpacing)) {
            if (item != null) {
                LoopReadingCard(
                    item = item,
                    progress = progress,
                    overline = orderCard?.overline ?: "Continue reading",
                    coverImageUrlProvider = coverImageUrlProvider,
                    onCoverVisible = onCoverVisible,
                    imageVariant = gridMetrics.coverImageVariant,
                    onContinue = orderCard?.onRead ?: { onItemSelected(item) },
                    continueLabel = orderCard?.readLabel ?: "Continue",
                    actionContext = itemActionContext,
                    timeLeftMillis = timeLeftMillis,
                    footnote = orderCard?.thenLine,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
            if (selectedTab != null) {
                LibraryShelfTabsBand(
                    state = state,
                    tabs = tabs,
                    selectedTab = selectedTab,
                    onTabSelected = { tab -> selection.homeShelf = tab.browserKind },
                    readingCardItemId = cardItemId,
                    itemActionContext = itemActionContext,
                    coverImageUrlProvider = coverImageUrlProvider,
                    covers = covers,
                    spacing = spacing,
                    selection = selection,
                    onItemSelected = onItemSelected,
                    onSeeAll = onBrowseShelf,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}

internal val StackedSpacing = 14.dp
internal val ShelfRowGap = 18.dp
internal fun LibraryGridMetrics.shelfSpacing(pane: Boolean): Dp = if (pane) 12.dp else spacing + 3.dp
internal fun shelfCoverGap(pane: Boolean): Dp = if (pane) ShelfRowGap else 10.dp

@Composable
internal fun shelfCoverWidth(available: Dp, spacing: Dp, pane: Boolean): Dp {
    // Use the Loop strip width on phones. A partially visible jacket cues horizontal scrolling.
    // Round down in pixels so the last cover never wraps on fractional densities.
    val columns = if (pane) PaneColumns else StripColumns
    return with(LocalDensity.current) {
        val usable = available.roundToPx() - spacing.roundToPx() * (columns - 1)
        val width = (usable / columns).toDp()
        when {
            pane -> width
            fontScale > 1.15f -> width.coerceIn(135.dp, 180.dp)
            else -> minOf(135.dp, (available - spacing) / 2)
        }
    }
}

internal const val PaneColumns = 4
private const val StripColumns = 3

@Composable
private fun ShelfPrefetch(
    browseContextKey: String,
    state: LibraryShelvesState,
    gridMetrics: LibraryGridMetrics,
    coverPrefetchKeyProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
) {
    // Keys carry the cover version, so they are rebuilt when covers are reset or refreshed.
    val coverGeneration = LocalLibraryCoverGeneration.current
    val previewCoverTargets = remember(state, gridMetrics, coverPrefetchKeyProvider, coverGeneration) {
        shelfPreviewCoverPrefetchTargets(
            sections = listOf(
                state.continueReading.map(ContinueReadingShelfItem::item),
                state.nextInSeries.map(NextInSeriesShelfItem::item),
                state.recentlyFinished.map(RecentlyFinishedShelfItem::item),
            ),
            itemLimitPerSection = ShelfPreviewItemLimit,
            variant = gridMetrics.coverImageVariant,
            coverPrefetchKeyProvider = coverPrefetchKeyProvider,
        )
    }

    LibraryShelvesPreviewCoverPrefetcher(
        browseContextKey = browseContextKey,
        coverLoadingEnabled = true,
        targets = previewCoverTargets,
        variant = gridMetrics.coverImageVariant,
        onCoverVisible = onCoverVisible,
    )
}
