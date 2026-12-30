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
import androidx.compose.foundation.rememberOverscrollEffect
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.ui.components.AppPlaceTab
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalAppDockInset
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.AppMotion

/**
 * The journal: the period's name with its arrows and Month / Year, then Days or the period in lit panels
 * (see [journalLayout]). The panels pile up independently in two columns on wide tablets,
 * or in one column on smaller screens and with large text. An empty panel steps aside,
 * and a period with nothing at all shows one empty state. Days, books and names open the
 * journal's side sheet.
 */
@Composable
fun JournalStatsContent(
    display: JournalDisplay?,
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
    // Null until the finished lists arrive. An empty list means there are none.
    finishedLists: List<JournalFinishedList>? = emptyList(),
    listCover: JournalListCover? = null,
    onOpenLibrary: (() -> Unit)? = null,
    onSource: (JournalSourceChoice) -> Unit = {},
) {
    val now = rememberJournalNowEpochMillis()
    val selection = rememberJournalSelection(display?.firstAt, now)
    val choice = display?.choice
    var sheetPages by remember(choice) { mutableStateOf<List<JournalSheetPage>>(emptyList()) }
    val covers = remember(coverImageUrlProvider, onCoverVisible) { JournalCovers(coverImageUrlProvider, onCoverVisible) }
    val actions = remember(selection, choice) {
        JournalPageActions(open = { sheetPages = listOf(it) }, openMonth = selection::openMonth)
    }
    val shown = display?.let { rememberJournalPeriodDisplay(it, sourceOrder, selection, covers, finishedLists, listCover, actions) }
    val page = shown?.page
    val days = shown?.let { rememberJournalDays(it.page.overview, it.display.history, now, selection.view) }
    var opened by remember { mutableStateOf(false) }
    if (!opened && days != null) SideEffect { opened = true }
    val current = shown?.display ?: display
    val tabs = if (opened || days != null) current?.tabs(sourceOrder, onSource).orEmpty() else emptyList()
    CompositionLocalProvider(LocalJournalSourceLabels provides (current?.labels ?: JournalSourceLabels())) {
        JournalPageColumn(
            page, days, tabs, selection, current?.history?.firstAt, now, contentTopInset, besideMenuButton,
            onScrolledChanged, onOpenLibrary, current?.choice?.key, modifier.fillMaxSize(),
        )
        if (page != null && sheetPages.isNotEmpty()) {
            JournalSheet(
                pages = sheetPages,
                model = page,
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
}

/** The page itself: the header, then the period's panels, or what an empty period or an empty journal says. */
@Composable
private fun JournalPageColumn(
    page: JournalPage?,
    days: List<JournalDaysRow>?,
    tabs: List<AppPlaceTab>,
    selection: JournalSelection,
    firstAt: Long?,
    now: Long,
    topInset: Dp,
    besideMenuButton: Boolean,
    onScrolledChanged: (Boolean) -> Unit,
    onOpenLibrary: (() -> Unit)?,
    source: String?,
    modifier: Modifier = Modifier,
) {
    val overviewState = rememberJournalOverviewState(source)
    val daysState = key(selection.period, selection.start) { rememberLazyListState() }
    val showDays = !days.isNullOrEmpty()
    val loading = page == null || days == null
    if (loading || showDays) SideEffect { overviewState.visible = emptyList() }
    val scrolled by remember(overviewState, daysState, showDays, loading) {
        derivedStateOf { if (showDays) daysState.canScrollBackward else !loading && overviewState.scrolled }
    }
    val latestOnScrolledChanged by rememberUpdatedState(onScrolledChanged)
    LaunchedEffect(scrolled) { latestOnScrolledChanged(scrolled) }
    val firstVisit = page?.firstVisit == true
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
                    tabs = tabs,
                    title = selection.period.title(selection.start),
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
        val centered = Modifier.align(Alignment.CenterHorizontally).padding(horizontal = sidePadding).widthIn(max = JournalMaxWidth)
        if (page == null || days == null) {
            JournalLoadingPanels(centered)
        } else if (days.isEmpty()) {
            JournalPanelsList(page, selection, now, overviewState, if (firstVisit) top else 0.dp, firstVisit, onOpenLibrary)
        } else {
            JournalDaysList(page, days, now, daysState, centered.weight(1f).fillMaxWidth().clipToBounds())
        }
    }
}

@Composable
private fun ColumnScope.JournalPanelsList(
    page: JournalPage,
    selection: JournalSelection,
    now: Long,
    state: JournalOverviewState,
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
        val wide = journalWide(width, currentAppWindowHeight(), LocalDensity.current.fontScale)
        val period = JournalPlacePeriod(overview.period, overview.periodStartEpochMillis)
        val cards = remember(page, wide) { journalLayout(page.month, wide, page.slots) }
        if (wide && !page.isEmpty) {
            JournalOverviewColumns(
                page, period, cards, now, width, viewport, state,
                Modifier.align(Alignment.TopCenter).padding(horizontal = sidePadding).widthIn(max = JournalMaxWidth),
            )
            return@BoxWithConstraints
        }
        val listState = rememberJournalPanelList(state, period, wide, page.panelsLoading)
        LazyColumn(
            state = listState,
            overscrollEffect = if (wide) null else rememberOverscrollEffect(),
            modifier = Modifier.fillMaxSize().testTag("journal-overview-0"),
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
            if (page.isEmpty) {
                section("empty") {
                    JournalEmptyPeriod(overview, page.lastAt, selection::select, onOpenLibrary)
                }
                return@LazyColumn
            }
            section(JournalPanelsKey) {
                JournalPagePanels(page, now, width, viewport, listState, state.anchor, cards)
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
