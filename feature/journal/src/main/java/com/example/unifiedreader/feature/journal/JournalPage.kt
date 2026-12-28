package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.journal.JournalItemSummary
import com.example.unifiedreader.ui.components.AppCardPile
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.rememberAppCardPileAnchor

/** What a tap in a panel does: [open] a page of the side sheet, or turn the journal to a month of its year. */
internal class JournalPageActions(val open: (JournalSheetPage) -> Unit, val openMonth: (Int) -> Unit)

/** One period's panels: what they show, and what a tap in them opens. */
internal class JournalPage(
    val overview: JournalPeriodOverview,
    val snapshot: JournalSnapshot,
    val covers: JournalCovers,
    val lists: List<JournalFinishedList>,
    val listCover: JournalListCover?,
    actions: JournalPageActions,
) {
    val open = actions.open
    val openMonth = actions.openMonth
    val month = overview.period == JournalPeriod.MONTH
    val loading = snapshot.booksLoading
    val hours = overview.hourlyReading(snapshot.sessions)
    val mostRead =
        if (overview.showsMostRead) journalMostReadGroups(overview.topFacets, overview.mediaByItemId()) else emptyList()

    /** The panels with something to say. */
    val slots: Set<JournalSlot> = buildSet {
        val reading = overview.whatYouRead()
        val months = overview.averageReadingTimeBuckets
        add(JournalSlot.ReadingDays)
        if (loading || reading.read.isNotEmpty() || reading.opened.isNotEmpty()) add(JournalSlot.WhatYouRead)
        if (months.any { bucket -> bucket.totalMillis > 0L }) add(JournalSlot.WhenYouRead)
        if (!month && journalBusiestMonth(months) != null) add(JournalSlot.TimeByMonth)
        if (overview.pagesBars().any { bar -> bar.pages > 0 }) add(JournalSlot.Pages)
        if (overview.finishedItems.isNotEmpty()) add(JournalSlot.Finished)
        if (lists.isNotEmpty() && listCover != null) add(JournalSlot.Lists)
        if (overview.ratings() != null) add(JournalSlot.Ratings)
        if (mostRead.isNotEmpty()) add(JournalSlot.MostRead)
    }

    val openItem = { summary: JournalItemSummary -> open(JournalSheetPage.Item(summary.item.itemId)) }
    val openDay = { day: JournalActivityDay -> open(JournalSheetPage.Day(day)) }
}

internal const val JournalPanelsKey = "panels"

/** Keep the bounded set of cards in one list item so pinned cards survive their natural scroll positions. */
@Composable
internal fun JournalPagePanels(page: JournalPage, now: Long, width: Dp, viewport: Dp, listState: LazyListState) {
    val wide = journalWide(width, currentAppWindowHeight(), LocalDensity.current.fontScale)
    val slots = remember(page, wide) { journalLayout(page.month, wide, page.slots) }
    val columnWidth = if (wide) (width - AppLayout.gridGap) / 2 else width
    AppCardPile(
        items = slots,
        columns = if (wide) 2 else 1,
        viewport = viewport,
        scrolled = {
            val info = listState.layoutInfo
            val top = info.visibleItemsInfo.firstOrNull { it.key == JournalPanelsKey }?.offset
            if (top == null) 0f else (info.viewportStartOffset - top).toFloat()
        },
        after = AppLayout.contentBottom,
        anchor = rememberAppCardPileAnchor(),
        onReturn = { pixels -> listState.dispatchRawDelta(pixels) },
    ) { slot ->
        JournalPagePanel(page, slot, now, columnWidth - AppLayout.inset * 2)
    }
}

@Composable
private fun JournalPagePanel(page: JournalPage, slot: JournalSlot, now: Long, innerWidth: Dp, modifier: Modifier = Modifier) {
    val overview = page.overview
    val summary = remember(overview, now) { overview.summary(now) }
    when (slot) {
        JournalSlot.WhenYouRead -> JournalWhenYouReadPanel(
            buckets = page.hours, pace = summary.paceLine(),
            wide = innerWidth >= JournalSideBySideMinWidth, modifier = modifier,
        )
        JournalSlot.ReadingDays -> if (page.month) {
            JournalMonthReadingDaysPanel(overview, summary, now, onDaySelected = page.openDay, modifier = modifier)
        } else {
            JournalYearReadingDaysPanel(overview, summary, onMonthSelected = page.openMonth, modifier = modifier)
        }
        JournalSlot.Ratings -> JournalRatingsPanel(overview, page.covers, page.openItem, page.open, modifier)
        JournalSlot.Pages -> JournalPagesPanel(overview, summary, now, page.openDay, page.openMonth, modifier)
        JournalSlot.TimeByMonth -> JournalTimeByMonthPanel(overview, now, page.openMonth, modifier)
        JournalSlot.WhatYouRead -> JournalWhatYouReadPanel(
            overview, page.loading, page.covers, innerWidth, page.openItem,
            onSeeAll = { page.open(JournalSheetPage.ReadingTime) }, modifier = modifier,
        )
        JournalSlot.Finished -> JournalFinishedPanel(
            overview, page.covers, innerWidth, page.openItem,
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
