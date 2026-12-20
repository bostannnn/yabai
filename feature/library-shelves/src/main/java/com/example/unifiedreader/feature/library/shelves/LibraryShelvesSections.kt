package com.example.unifiedreader.feature.library.shelves

import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.foundation.clickable
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.components.LoopLayout
import androidx.compose.foundation.background
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.FlowRow
import com.example.unifiedreader.feature.library.LocalLibraryReadingPane
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.ui.platform.testTag
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.LibraryItemActionContext
import com.example.unifiedreader.feature.library.LibraryItemPageButton
import com.example.unifiedreader.feature.library.isDownloaded
import com.example.unifiedreader.feature.library.menu.LibraryItemMenuButtonStyle
import com.example.unifiedreader.ui.components.AppTabPill
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.theme.AppMotion

/** The three shelves as tabs, in their fixed order. */
internal enum class LibraryShelfTab(
    val label: String,
    val browserKind: LibraryShelfBrowserKind,
) {
    InProgress("In progress", LibraryShelfBrowserKind.ContinueReading),
    UpNext("Up next", LibraryShelfBrowserKind.NextInSeries),
    Finished("Finished", LibraryShelfBrowserKind.RecentlyFinished),
}

/** Counts and See all always include the banner book. A lone book stays actionable in its own shelf. */
internal fun libraryShelfTabCounts(state: LibraryShelvesState): List<Pair<LibraryShelfTab, Int>> = listOf(
    LibraryShelfTab.InProgress to state.continueReading.size,
    LibraryShelfTab.UpNext to state.nextInSeries.size,
    LibraryShelfTab.Finished to state.recentlyFinished.size,
).filter { (_, count) -> count > 0 }

@Composable
private fun LibraryShelfTabs(
    tabs: List<Pair<LibraryShelfTab, Int>>,
    selectedTab: LibraryShelfTab,
    onTabSelected: (LibraryShelfTab) -> Unit,
    onSeeAll: (LibraryShelfBrowserKind) -> Unit,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (tabs.size == 1) {
            Row(
                Modifier.weight(1f).semantics {
                    heading()
                    selected = true
                }
                    .clickable { onSeeAll(selectedTab.browserKind) }.padding(vertical = AppLayout.headingGap),
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    selectedTab.label, style = MaterialTheme.typography.titleMedium.copy(
                        fontSize = 18.sp, fontWeight = FontWeight.Bold,
                    ),
                    color = LocalLoopColors.current.onBackground,
                )
                Text(
                    appCount(tabs.single().second), style = MaterialTheme.typography.labelMedium,
                    color = LocalLoopColors.current.muted,
                )
            }
        } else {
            // A third shelf or larger labels may wrap. No tab is hidden beyond a horizontal clip.
            val inset = if (tabs.size > 2) 6.dp else 16.dp
            FlowRow(
                modifier = Modifier
                    .weight(1f)
                    .selectableGroup()
                    .background(
                        LocalLoopColors.current.raised,
                        androidx.compose.foundation.shape.RoundedCornerShape(LoopLayout.controlRadius),
                    )
                    .padding(LoopLayout.segmentInset),
                horizontalArrangement = Arrangement.SpaceEvenly,
            ) {
                tabs.forEach { (tab, count) ->
                    AppTabPill(
                        label = tab.label, segmented = true,
                        contentPadding = PaddingValues(horizontal = inset),
                        count = count,
                        selected = tab == selectedTab,
                        onClick = { onTabSelected(tab) },
                    )
                }
            }
        }
        AppTextButton(onClick = { onSeeAll(selectedTab.browserKind) }) {
            Text(
                text = "See all",
                color = LocalLoopColors.current.action,
                style = MaterialTheme.typography.labelLarge.copy(fontSize = 14.sp, fontWeight = FontWeight.SemiBold),
            )
        }
    }
}

/** The shelf uses its own cover size, independent of the catalog density below or beside it. */
@Composable
internal fun LibraryShelfTabsBand(
    state: LibraryShelvesState,
    tabs: List<Pair<LibraryShelfTab, Int>>,
    selectedTab: LibraryShelfTab,
    onTabSelected: (LibraryShelfTab) -> Unit,
    readingCardItemId: String?,
    itemActionContext: LibraryItemActionContext,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    covers: ShelfCoverLayout,
    spacing: Dp,
    selection: LibraryShelfBrowserViewState,
    onItemSelected: (ReadableItem) -> Unit,
    onSeeAll: (LibraryShelfBrowserKind) -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier = modifier) {
        LibraryShelfTabs(tabs, selectedTab, onTabSelected, onSeeAll)
        val pane = LocalLibraryReadingPane.current
        val slide = with(LocalDensity.current) { 12.dp.roundToPx() }
        AnimatedContent(
            targetState = selectedTab,
            transitionSpec = {
                (fadeIn(AppMotion.effects()) + slideInHorizontally(AppMotion.spatial<IntOffset>()) { slide }) togetherWith
                    fadeOut(tween(durationMillis = 90))
            },
            contentAlignment = Alignment.TopStart,
            label = "libraryShelfStrip",
            modifier = Modifier.padding(top = shelfCoverGap(pane)),
        ) { tab ->
            val single = tab == LibraryShelfTab.InProgress && state.continueReading.size == 1
            val strip = Modifier.testTag("shelf-strip-" + tab.name)
            FlowRow(
                modifier = if (pane || single) strip.fillMaxWidth() else strip.horizontalScroll(
                    selection.stripScroll.getValue(tab.browserKind),
                ),
                horizontalArrangement = Arrangement.spacedBy(spacing),
                verticalArrangement = Arrangement.spacedBy(ShelfRowGap),
                maxItemsInEachRow = if (pane) PaneColumns else Int.MAX_VALUE,
            ) {
                shelfPreview(state, tab, readingCardItemId, itemActionContext).forEach { preview ->
                    ShelfStripCard(
                        item = preview.item,
                        supportingText = preview.subtitle,
                        trailingText = preview.meta,
                        accentColor = MaterialTheme.colorScheme.onSurfaceVariant,
                        progress = preview.progress,
                        itemActionContext = itemActionContext,
                        coverImageUrlProvider = coverImageUrlProvider,
                        covers = covers,
                        onItemSelected = onItemSelected,
                    )
                }
                if (single) {
                    Text(
                        text = "Only one book in progress.",
                        modifier = Modifier.weight(1f).align(Alignment.CenterVertically),
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
            }
        }
    }
}

/**
 * Today's shelf card: the cover with a progress bar while started, the title, a line and a meta
 * line. The meta line is neutral like the grid's, not a colour per shelf.
 */
@Composable
private fun ShelfStripCard(
    item: ReadableItem,
    supportingText: String,
    trailingText: String,
    accentColor: Color,
    progress: ItemProgressSummary?,
    itemActionContext: LibraryItemActionContext,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    covers: ShelfCoverLayout,
    onItemSelected: (ReadableItem) -> Unit,
) {
    val isComplete = progress?.let { it.isFinished || it.fraction >= 0.999f } == true
    ShelfPreviewCard(
        item = item,
        title = item.libraryPrimaryText(),
        supportingText = supportingText,
        trailingText = trailingText,
        coverImageUrlProvider = coverImageUrlProvider,
        covers = covers,
        onClick = { onItemSelected(item) },
        accentColor = accentColor,
        menuContent = {
            LibraryItemPageButton(
                item = item,
                actionContext = itemActionContext,
                buttonStyle = LibraryItemMenuButtonStyle.ShelfOverlay,
                coverImageUrlProvider = coverImageUrlProvider,
                onRead = { onItemSelected(item) },
            )
        },
        progressFraction = progress?.tileBarFraction,
        isDownloaded = itemActionContext.isDownloaded(item),
        isRead = isComplete,
    )
}

internal data class ShelfPreview(
    val item: ReadableItem,
    val subtitle: String,
    val meta: String,
    val progress: ItemProgressSummary?,
)

internal fun shelfPreview(
    state: LibraryShelvesState,
    tab: LibraryShelfTab,
    readingCardItemId: String?,
    context: LibraryItemActionContext,
): List<ShelfPreview> = when (tab) {
    LibraryShelfTab.InProgress -> state.continueReading.asSequence()
        .filter { state.continueReading.size == 1 || it.item.id != readingCardItemId }
        .take(ShelfStripItemLimit)
        .map { ShelfPreview(it.item, it.tileSupportingText(), it.tileMetaText(), it.progress) }
        .toList()
    LibraryShelfTab.UpNext -> state.nextInSeries.take(ShelfStripItemLimit).map {
        ShelfPreview(it.item, it.tileSupportingText(), it.tileMetaText(), context.progressByItemId[it.item.id])
    }
    LibraryShelfTab.Finished -> state.recentlyFinished.take(ShelfStripItemLimit).map {
        ShelfPreview(it.item, it.tileSupportingText(), it.tileMetaText(System.currentTimeMillis()), it.progress)
    }
}

/** Cards per strip; the strip scrolls sideways and See all opens the whole shelf. */
internal const val ShelfStripItemLimit = 12

/** Covers prefetched per shelf ahead of the strip being shown. */
internal const val ShelfPreviewItemLimit = 4
