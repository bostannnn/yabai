package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.journal.JournalItemSummary
import com.example.unifiedreader.ui.components.AppCardPile
import com.example.unifiedreader.ui.components.AppCardPileAnchor
import com.example.unifiedreader.ui.components.AppLayout

/** What a tap in a panel does: [open] a page of the side sheet, or turn the journal to a month of its year. */
internal class JournalPageActions(val open: (JournalSheetPage) -> Unit, val openMonth: (Int) -> Unit)

/** Both figures can reach across the selected month or year. */
internal class JournalHistory(val snapshot: JournalSnapshot) {
    val firstAt = snapshot.firstJournalAtEpochMillis()
    val reading = countedReading(snapshot.events, snapshot.sessions)
    val sittings = reading.sittings
    val daysRead = reading.readingDays()
    val lastAt = reading.lastAt
}

/** One period's panels: what they show, and what a tap in them opens. */
internal class JournalPage(
    val overview: JournalPeriodOverview,
    history: JournalHistory,
    val covers: JournalCovers,
    lists: List<JournalFinishedList>?,
    val listCover: JournalListCover?,
    actions: JournalPageActions,
) {
    val snapshot = history.snapshot
    val daysRead = history.daysRead
    val lastAt = history.lastAt
    val open = actions.open
    val openMonth = actions.openMonth
    val month = overview.period == JournalPeriod.MONTH
    val loading = snapshot.booksLoading
    // Lists arrive separately. Keep the saved deal until both sources have answered.
    val panelsLoading = loading || lists == null
    val lists = lists.orEmpty()
    val counted = history.reading
    val reads = counted.readsByItem
    val summaries = snapshot.itemSummaries.associateBy { it.item.itemId }
    val reading = overview.whatYouRead(counted)
    val finishedTitles = overview.browserTitles(false, reading)
    val waitingTitles = finishedTitles.filter { it.needsRating }
    val ratedTitles = overview.browserTitles(null, reading)
    val ratings = overview.ratings(ratedTitles)
    val hours = overview.hoursFrom(history.sittings)
    val rhythm = overview.rhythmFrom(history.sittings)
    val sittings = sittingFigures(history.sittings.startingIn(overview))
    val mostRead =
        if (overview.showsMostRead) journalMostReadGroups(overview.topFacets, overview.mediaByItemId()) else emptyList()

    /** The panels with something to say. */
    val slots: Set<JournalSlot> = buildSet {
        val months = overview.averageReadingTimeBuckets
        if (!overview.isEmpty) add(JournalSlot.ReadingDays)
        if (rhythm != null) add(JournalSlot.Rhythm)
        if (sittings != null) add(JournalSlot.Sittings)
        if (loading || reading.read.isNotEmpty() || reading.opened.isNotEmpty()) add(JournalSlot.WhatYouRead)
        if (months.any { bucket -> bucket.totalMillis > 0L }) add(JournalSlot.WhenYouRead)
        if (!month && journalBusiestMonth(months) != null) add(JournalSlot.TimeByMonth)
        if (overview.pagesBars().any { bar -> bar.pages > 0 }) add(JournalSlot.Pages)
        if (overview.finishedItems.isNotEmpty()) add(JournalSlot.Finished)
        if (this@JournalPage.lists.isNotEmpty() && listCover != null) add(JournalSlot.Lists)
        if (ratings != null) add(JournalSlot.Ratings)
        if (mostRead.isNotEmpty()) add(JournalSlot.MostRead)
    }

    val isEmpty = overview.isEmpty && JournalSlot.Lists !in slots
    val firstVisit = isEmpty && history.firstAt == null && !loading

    val openItem = { summary: JournalItemSummary -> open(JournalSheetPage.Item(summary.item.itemId)) }
    val openDay = { day: JournalActivityDay -> open(JournalSheetPage.Day(day.localDayKey)) }
}

internal const val JournalPanelsKey = "panels"

@Composable
internal fun rememberJournalSummary(page: JournalPage, now: Long): JournalSummary =
    remember(page.overview, page.daysRead, now) { page.overview.summary(now, page.daysRead) }

/** Keep the bounded set of cards in one list item so pinned cards survive their natural scroll positions. */
@Composable
internal fun JournalPagePanels(
    page: JournalPage,
    now: Long,
    width: Dp,
    viewport: Dp,
    listState: LazyListState,
    anchor: AppCardPileAnchor,
    slots: List<JournalSlot>,
    summary: JournalSummary = rememberJournalSummary(page, now),
    independent: Boolean = false,
) {
    AppCardPile(
        items = slots,
        columns = 1,
        independent = independent,
        viewport = viewport,
        scrolled = {
            val info = listState.layoutInfo
            val top = info.visibleItemsInfo.firstOrNull { it.key == JournalPanelsKey }?.offset
            if (top == null) 0f else (info.viewportStartOffset - top).toFloat()
        },
        after = AppLayout.contentBottom,
        anchor = anchor,
        onReturn = { pixels -> listState.dispatchRawDelta(pixels) },
    ) { slot ->
        JournalPagePanel(page, slot, summary, now, width - AppLayout.inset * 2)
    }
}

@Composable
private fun JournalPagePanel(
    page: JournalPage,
    slot: JournalSlot,
    summary: JournalSummary,
    now: Long,
    innerWidth: Dp,
    modifier: Modifier = Modifier,
) {
    val overview = page.overview
    when (slot) {
        JournalSlot.WhenYouRead -> JournalWhenYouReadPanel(
            buckets = page.hours, pace = summary.paceLine(), readingDays = summary.readingDays,
            wide = innerWidth >= JournalSideBySideMinWidth, modifier = modifier,
        )
        JournalSlot.ReadingDays -> if (page.month) {
            JournalMonthReadingDaysPanel(overview, summary, now, onDaySelected = page.openDay, modifier = modifier)
        } else {
            JournalYearReadingDaysPanel(overview, summary, onMonthSelected = page.openMonth, modifier = modifier)
        }
        JournalSlot.Rhythm -> JournalRhythmPanel(checkNotNull(page.rhythm), modifier)
        JournalSlot.Sittings -> JournalSittingsPanel(checkNotNull(page.sittings), modifier)
        JournalSlot.Ratings -> JournalRatingsPanel(checkNotNull(page.ratings), page.covers, page.openItem, page.open, modifier)
        JournalSlot.Pages -> JournalPagesPanel(overview, summary, now, page.openDay, page.openMonth, modifier)
        JournalSlot.TimeByMonth -> JournalTimeByMonthPanel(overview, now, page.openMonth, modifier)
        JournalSlot.WhatYouRead -> JournalWhatYouReadPanel(
            page.reading, page.loading, page.covers, innerWidth, page.openItem,
            onSeeAll = { page.open(JournalSheetPage.ReadingTime) }, modifier = modifier,
        )
        JournalSlot.Finished -> JournalFinishedPanel(
            page.finishedTitles, page.covers, innerWidth, page.openItem,
            onSeeAll = { page.open(JournalSheetPage.Finished(waitingOnly = false)) }, modifier = modifier,
        )
        JournalSlot.MostRead -> JournalMostReadPanel(
            groups = page.mostRead, finishedCount = overview.finishedItems.size, innerWidth = innerWidth,
            onRowSelected = { group, row -> page.open(JournalSheetPage.Name(group, row)) },
            onSeeAll = { group -> page.open(JournalSheetPage.AllNames(group)) }, modifier = modifier,
        )
        JournalSlot.Lists -> page.listCover?.let { cover ->
            JournalFinishedListsPanel(page.lists, overview.periodName(), cover = cover, modifier = modifier)
        }
    }
}

private val JournalSideBySideMinWidth = 560.dp // the total beside its chart from here
