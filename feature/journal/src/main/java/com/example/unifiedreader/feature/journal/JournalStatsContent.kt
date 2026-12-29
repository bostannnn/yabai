package com.example.unifiedreader.feature.journal

import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.ui.components.AppCardPileAnchor
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalAppDockInset
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.components.rememberAppCardPileAnchor
import com.example.unifiedreader.ui.theme.AppMotion
import java.time.ZoneId

/**
 * The journal: the period's name with its arrows and Month / Year, then Days or the period in lit panels
 * (see [journalLayout]). The panels pile up independently in two columns on wide tablets,
 * or in one column on smaller screens and with large text. An empty panel steps aside,
 * and a period with nothing at all shows one empty state. Days, books and names open the
 * journal's side sheet.
 */
@Composable
fun JournalStatsContent(
    snapshot: JournalSnapshot,
    sourceOrder: List<SourceType>,
    onDeleteItemJournal: (String) -> Unit,
    onSaveJournalEntry: (JournalItemRef, Int?, String) -> Unit,
    modifier: Modifier = Modifier,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String? = { item, _ -> item.coverUrl },
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit = { _, _ -> },
    onOpenInLibrary: ((ReadableItem) -> Unit)? = null,
    contentTopInset: Dp = 0.dp,
    // The app's menu button floats where the header starts (a phone on its side), so the header makes room.
    besideMenuButton: Boolean = false,
    // Whether anything has scrolled under the bar (it then needs its glass).
    onScrolledChanged: (Boolean) -> Unit = {},
    // Lists read to the end; the period's show under its finished books.
    finishedLists: List<JournalFinishedList> = emptyList(),
    listCover: JournalListCover? = null,
    onOpenLibrary: (() -> Unit)? = null,
) {
    val now = rememberJournalNowEpochMillis()
    val firstJournalAt = remember(snapshot) { snapshot.firstJournalAtEpochMillis() }
    val selection = rememberJournalSelection(firstJournalAt ?: now, now)
    var sheetPages by remember { mutableStateOf<List<JournalSheetPage>>(emptyList()) }
    val period = selection.period
    val start = selection.start
    val overview = remember(snapshot, period, start, sourceOrder) {
        computePeriodOverview(snapshot = snapshot, period = period, referenceEpochMillis = start, sourceOrder = sourceOrder)
    }
    val covers = remember(coverImageUrlProvider, onCoverVisible) { JournalCovers(coverImageUrlProvider, onCoverVisible) }
    val history = remember(snapshot, ZoneId.systemDefault()) { JournalHistory(snapshot) }
    val page = remember(overview, history, covers, finishedLists, listCover, selection) {
        val lists = finishedLists.filter { it.finishedAtEpochMillis in overview.periodStartEpochMillis until overview.periodEndEpochMillis }
        val actions = JournalPageActions(open = { sheetPages = listOf(it) }, openMonth = selection::openMonth)
        JournalPage(overview, history, covers, lists, listCover, actions)
    }
    val days = rememberJournalDays(overview, history, now, selection.view)
    JournalPageColumn(
        page, days, selection, now, contentTopInset, besideMenuButton, onScrolledChanged, onOpenLibrary, modifier.fillMaxSize(),
    )
    if (sheetPages.isNotEmpty()) {
        JournalSheet(
            pages = sheetPages,
            overview = overview,
            itemSummaries = snapshot.itemSummaries,
            coverImageUrlProvider = coverImageUrlProvider,
            onCoverVisible = onCoverVisible,
            onOpenPage = { next -> sheetPages = if (next is JournalSheetPage.AllNames) listOf(next) else sheetPages + next },
            onFinishedTab = { waiting -> sheetPages = listOf(JournalSheetPage.Finished(waiting)) },
            onBack = { sheetPages = sheetPages.dropLast(1) },
            onSaveJournalEntry = onSaveJournalEntry,
            onRemoveItem = onDeleteItemJournal,
            onOpenInLibrary = onOpenInLibrary,
            onDismiss = { sheetPages = emptyList() },
        )
    }
}

/** The page itself: the header, then the period's panels, or what an empty period or an empty journal says. */
@Composable
private fun JournalPageColumn(
    page: JournalPage,
    days: List<JournalDaysRow>,
    selection: JournalSelection,
    now: Long,
    topInset: Dp,
    besideMenuButton: Boolean,
    onScrolledChanged: (Boolean) -> Unit,
    onOpenLibrary: (() -> Unit)?,
    modifier: Modifier = Modifier,
) {
    val overviewState = rememberLazyListState()
    val anchor = rememberAppCardPileAnchor()
    val daysState = key(selection.period, selection.start) { rememberLazyListState() }
    val listState = if (days.isEmpty()) overviewState else daysState
    val scrolled by remember(listState) { derivedStateOf { listState.canScrollBackward } }
    val latestOnScrolledChanged by rememberUpdatedState(onScrolledChanged)
    LaunchedEffect(scrolled) { latestOnScrolledChanged(scrolled) }
    val overview = page.overview
    val firstAt = remember(page.snapshot) { page.snapshot.firstJournalAtEpochMillis() }
    val firstVisit = overview.isEmpty && firstAt == null && !page.loading
    val sidePadding = appGutter()
    // Half of it beside the menu button puts the two on one line.
    val top = topInset + if (besideMenuButton) AppLayout.contentTop / 2 else AppLayout.contentTop
    Column(modifier) {
        // The period and Month / Year stay; the panels pile up under them.
        if (!firstVisit) {
            Box(
                modifier = Modifier.fillMaxWidth()
                    .padding(start = sidePadding, top = top, end = sidePadding, bottom = AppLayout.gridGap),
                contentAlignment = Alignment.TopCenter,
            ) {
                JournalHeader(
                    title = if (page.month) overview.monthLabel() else overview.yearLabel(),
                    selection = selection,
                    canNavigatePrevious = selection.start > periodBounds(selection.period, firstAt ?: now).first,
                    canNavigateNext = selection.start < periodBounds(selection.period, now).first,
                    onPrevious = { selection.shift(-1) },
                    onNext = { selection.shift(1) },
                    compact = currentAppWindowWidth() == AppWindowWidth.Compact,
                    modifier = Modifier.widthIn(max = JournalMaxWidth).fillMaxWidth()
                        .then(if (besideMenuButton) Modifier.padding(start = MenuButtonRoom) else Modifier),
                )
            }
        }
        if (days.isEmpty()) {
            JournalPanelsList(page, selection, now, overviewState, anchor, if (firstVisit) top else 0.dp, firstVisit, onOpenLibrary)
        } else {
            JournalDaysList(
                page, days, now, daysState,
                Modifier.weight(1f).align(Alignment.CenterHorizontally).padding(horizontal = sidePadding)
                    .widthIn(max = JournalMaxWidth).fillMaxWidth().clipToBounds(),
            )
        }
    }
}

@Composable
private fun ColumnScope.JournalPanelsList(
    page: JournalPage,
    selection: JournalSelection,
    now: Long,
    listState: LazyListState,
    anchor: AppCardPileAnchor,
    top: Dp,
    firstVisit: Boolean,
    onOpenLibrary: (() -> Unit)?,
) {
    val overview = page.overview
    BoxWithConstraints(Modifier.weight(1f).fillMaxWidth().clipToBounds()) {
        val sidePadding = appGutter()
        val width = (maxWidth - sidePadding * 2).coerceAtMost(JournalMaxWidth)
        val dockInset = LocalAppDockInset.current
        val viewport = journalPileViewport(maxHeight, dockInset)
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
            contentPadding = PaddingValues(
                start = sidePadding, top = top, end = sidePadding, bottom = AppLayout.contentBottom + dockInset,
            ),
        ) {
            if (firstVisit) {
                section("firstVisit") { JournalFirstVisit(onOpenLibrary) }
                return@LazyColumn
            }
            if (overview.isEmpty) {
                section("empty") {
                    JournalEmptyPeriod(overview, page.snapshot.lastReadAtEpochMillis(), selection::select, onOpenLibrary)
                }
                return@LazyColumn
            }
            section(JournalPanelsKey) {
                JournalPagePanels(page, now, width, viewport, listState, anchor)
            }
        }
    }
}

/** A section of the journal, centred and no wider than the journal's column. */
private fun LazyListScope.section(key: String, content: @Composable () -> Unit) {
    item(key = key) {
        // A period with more or fewer panels moves the sections instead of cutting.
        Box(
            modifier = Modifier
                .animateItem(
                    fadeInSpec = AppMotion.effects(),
                    placementSpec = AppMotion.spatial(IntOffset.VisibilityThreshold),
                    fadeOutSpec = AppMotion.effects(),
                )
                .widthIn(max = JournalMaxWidth)
                .fillMaxWidth(),
        ) { content() }
    }
}


private val JournalMaxWidth = 1140.dp
private val MenuButtonRoom = 56.dp
