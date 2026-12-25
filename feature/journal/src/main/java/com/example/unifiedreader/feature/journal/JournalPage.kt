package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.journal.JournalItemSummary
import com.example.unifiedreader.ui.components.AppLayout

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

@Composable
private fun JournalPagePanel(page: JournalPage, slot: JournalSlot, now: Long, place: JournalPlace, modifier: Modifier = Modifier) {
    val overview = page.overview
    val summary = remember(overview, now) { overview.summary(now) }
    when (slot) {
        JournalSlot.WhenYouRead -> JournalWhenYouReadPanel(
            buckets = page.hours, pace = summary.paceLine(),
            wide = place.innerWidth >= JournalSideBySideMinWidth, modifier = modifier,
        )
        JournalSlot.ReadingDays -> if (page.month) {
            JournalMonthReadingDaysPanel(overview, summary, now, onDaySelected = page.openDay, modifier = modifier)
        } else {
            JournalYearReadingDaysPanel(overview, summary, onMonthSelected = page.openMonth, modifier = modifier)
        }
        JournalSlot.Ratings -> JournalRatingsPanel(overview, page.covers, page.openItem, page.open, modifier, place.stretch)
        JournalSlot.Pages -> JournalPagesPanel(overview, summary, now, page.openDay, page.openMonth, modifier, place.stretch)
        JournalSlot.TimeByMonth -> JournalTimeByMonthPanel(overview, now, page.openMonth, modifier, place.stretch)
        JournalSlot.WhatYouRead -> JournalWhatYouReadPanel(
            overview, page.loading, page.covers, place.innerWidth, page.openItem,
            onSeeAll = { page.open(JournalSheetPage.ReadingTime) }, modifier = modifier,
        )
        JournalSlot.Finished -> JournalFinishedPanel(
            overview, page.covers, place.innerWidth, page.openItem,
            onSeeAll = { page.open(JournalSheetPage.Finished(waitingOnly = false)) }, modifier = modifier,
        )
        JournalSlot.MostRead -> JournalMostReadPanel(
            groups = page.mostRead, finishedCount = overview.finishedItems.size, innerWidth = place.innerWidth,
            onRowSelected = { group, row -> page.open(JournalSheetPage.Name(group, row)) },
            onSeeAll = { group -> page.open(JournalSheetPage.AllNames(group)) }, modifier = modifier,
        )
        JournalSlot.Lists -> page.listCover?.let { cover ->
            JournalFinishedListsPanel(page.lists, overview.periodName(), cover = cover, modifier = modifier)
        }
    }
}

/** Where a panel stands: the width inside its padding, and whether its row may ask for more height than it needs. */
private data class JournalPlace(val innerWidth: Dp, val stretch: Boolean)

/**
 * One row of the journal's grid. A lone panel is as tall as its content; otherwise each place
 * takes its span of the width, the row is as tall as its tallest place, and the panels of every
 * place share that height ([JournalStack]), so the row ends flush.
 */
@Composable
internal fun JournalGridRow(page: JournalPage, row: List<JournalCellLayout>, now: Long, width: Dp) {
    val single = row.singleOrNull()?.slots?.singleOrNull()
    if (single != null) {
        JournalPagePanel(page, single, now, JournalPlace(width - AppLayout.inset * 2, stretch = false))
        return
    }
    val free = width - AppLayout.gridGap * (row.size - 1)
    JournalSplitRow(weights = row.map(JournalCellLayout::span), gap = AppLayout.gridGap, modifier = Modifier.fillMaxWidth()) {
        row.forEach { cell ->
            val place = JournalPlace(free * cell.span / row.sumOf(JournalCellLayout::span) - AppLayout.inset * 2, stretch = true)
            JournalStack(gap = AppLayout.gridGap) {
                cell.slots.forEach { slot -> JournalPagePanel(page, slot, now, place, Modifier.fillMaxSize()) }
            }
        }
    }
}


private val JournalSideBySideMinWidth = 560.dp // the total beside its chart from here
