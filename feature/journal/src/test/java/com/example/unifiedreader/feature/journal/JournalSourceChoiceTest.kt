package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType.BOOKORBIT
import com.example.unifiedreader.core.model.SourceType.GRIMMORY
import com.example.unifiedreader.core.model.SourceType.KAVITA
import com.example.unifiedreader.core.model.SourceType.LOCAL
import com.example.unifiedreader.core.model.remoteItemId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalSourceChoiceTest {
    private val now = journalDate("2026-12-29", 12)
    private val computer = JournalStateComputer { now }
    private val copies = listOf(GRIMMORY, BOOKORBIT)
    private val sessions = copies.map { source ->
        figureSession(now, 30, source.remoteItemId("1")).copy(sourceType = source, itemTitle = "The Crossing")
    }
    private val raw = JournalSnapshot(
        sessions = sessions,
        events = sessions.map {
            figureEvent(it.endedAtEpochMillis, JournalReadingEventType.FINISHED).copy(
                id = it.id, sourceType = it.sourceType, itemId = it.itemId, itemTitle = it.itemTitle,
            )
        },
        entries = sessions.map { it.toItemRef().toJournalEntry(8, "", null, now) },
    )

    @Test
    fun `one server counts only its own sitting finish rating day and log`() {
        for (source in copies) {
            val one = raw.forJournalSource(JournalSourceChoice(source), computer)
            val summary = one.itemSummaries.single()
            assertEquals(source, summary.item.sourceType)
            assertEquals(source, one.entries.single().sourceType)
            assertEquals(source, one.events.single().sourceType)
            assertEquals(source, one.sessions.single().sourceType)
            val log = checkNotNull(journalReadingLog(summary, now))
            assertEquals(source, log.summary.item.sourceType)
            val sitting = log.rows.filterIsInstance<JournalDaysRow.Sitting>().single()
            assertEquals(source.remoteItemId("1"), sitting.summary.item.itemId)
            assertEquals("sitting:${one.sessions.single().id}", sitting.key)
            assertEquals("30 min", sitting.duration)
            assertEquals("1", log.count)
            assertEquals("30 min", log.facts.single { it.name == "total" }.value)
            assertEquals(30 * TestMinute, log.rows.filterIsInstance<JournalDaysRow.Day>().single().day.readingMillis)
            assertCounts(one, 1)
        }
    }

    @Test
    fun `All is the original computation including both copies`() {
        val original = computer.snapshot(raw.events, raw.sessions, raw.entries)
        val all = raw.forJournalSource(JournalSourceChoice.All, computer)
        assertEquals(original, all)
        assertCounts(all, 2)
        val logs = all.itemSummaries.map { checkNotNull(journalReadingLog(it, now)) }
        val visits = logs.map { it.rows.filterIsInstance<JournalDaysRow.Sitting>().single() }
        assertEquals(sessions.map { it.itemId }.toSet(), visits.map { it.summary.item.itemId }.toSet())
        assertEquals(sessions.map { "sitting:${it.id}" }.toSet(), visits.map { it.key }.toSet())
        assertEquals(FullHour, logs.sumOf { it.rows.filterIsInstance<JournalDaysRow.Day>().single().day.readingMillis })
    }

    @Test
    fun `All preserves catalog facets calendar streak and ordering in month and year`() {
        val catalog = sessions.associate { session ->
            session.itemId to ReadableItem(
                session.itemId, session.sourceType, session.libraryId, title = session.itemTitle, format = session.format,
                pageCount = 200, bookMetadata = BookMetadata(author = "A. Writer", genres = listOf("Adventure")),
            )
        }
        val yesterday = figureSession(journalDate("2026-12-28", 12), 10, sessions.last().itemId)
            .copy(sourceType = BOOKORBIT, itemTitle = "The Crossing", fromPage = 1, toPage = 6)
        val records = raw.copy(sessions = sessions.map { it.copy(fromPage = 6, toPage = 16) } + yesterday)
        val original = computer.snapshot(records.events, records.sessions, records.entries, catalog)
        val all = records.forJournalSource(JournalSourceChoice.All, computer, catalog)
        assertEquals(original, all)
        assertEquals(catalog, all.itemSummaries.associate { it.item.itemId to it.catalogItem })
        for (period in JournalPeriod.entries) {
            val before = computePeriodOverview(original, period, now)
            val after = computePeriodOverview(all, period, now)
            assertEquals(before, after)
            val groups = journalMostReadGroups(after.topFacets, after.mediaByItemId())
            assertEquals(journalMostReadGroups(before.topFacets, before.mediaByItemId()), groups)
            assertEquals(2, groups.single { it.title == "Authors" }.rows.single().books)
            assertEquals(before.whatYouRead(), after.whatYouRead())
            assertEquals(listOf(BOOKORBIT, GRIMMORY), after.whatYouRead().read.map { it.summary.item.sourceType })
            assertEquals(before.activityDays, after.activityDays)
            assertEquals(2, after.activityDays.sumOf { it.finishedBooks })
            assertEquals(25, after.activityDays.sumOf { it.pagesRead })
            assertEquals(before.pagesBars(), after.pagesBars())
            val summary = after.summary(now, all.readingEpochDays())
            assertEquals(before.summary(now, original.readingEpochDays()), summary)
            assertEquals(25, summary.pages)
            assertEquals(2, summary.currentRun)
            assertEquals(2, summary.longestRun?.length)
        }
    }

    private fun assertCounts(snapshot: JournalSnapshot, count: Int) {
        assertEquals(count, snapshot.monthStats.booksFinished)
        assertEquals(count, snapshot.yearStats.booksFinished)
        for (period in JournalPeriod.entries) {
            val overview = computePeriodOverview(snapshot, period, now)
            assertEquals(count * 30 * TestMinute, overview.stats.readingTimeMillis)
            assertEquals(count, journalSittings(snapshot.sessions).size)
            assertEquals(count, overview.finishedItems.size)
            assertEquals(count, overview.ratings()?.count)
            assertEquals(count, overview.whatYouRead().read.size)
            val days = journalDays(overview, snapshot, now)
            assertEquals(count, days.filterIsInstance<JournalDaysRow.Sitting>().size)
            assertEquals(count, days.filterIsInstance<JournalDaysRow.Mark>().size)
            val day = days.filterIsInstance<JournalDaysRow.Day>().single().day
            assertEquals(count, overview.dayEntries(day).size)
            assertEquals(count * 30 * TestMinute, day.readingMillis)
        }
    }

    @Test
    fun `each kind of history offers a tab in rail order with local last`() {
        val mixed = JournalSnapshot(
            sessions = sessions.take(1), events = raw.events.takeLast(1),
            entries = listOf(raw.entries.first().copy(sourceType = LOCAL, itemId = "file")),
        )
        val order = listOf(LOCAL, BOOKORBIT, KAVITA, GRIMMORY)
        assertEquals(listOf(BOOKORBIT, GRIMMORY, LOCAL), mixed.journalSources().inTabOrder(order))
        assertTrue(mixed.journalSources().showTabs)
        assertEquals("This device", JournalSourceChoice(LOCAL).label)
        val single = JournalSnapshot(entries = mixed.entries)
        assertFalse(single.journalSources().showTabs)
        assertTrue(JournalDisplay(single).tabs(order) {}.isEmpty())
        assertFalse(JournalSnapshot().journalSources().showTabs)
    }

    @Test
    fun `first look selects the rail tab and changing to All keeps both histories intact`() {
        val records = raw.copy(events = raw.events + raw.events.first().copy(
            id = "kavita", itemId = KAVITA.remoteItemId("5"), itemTitle = "Another", sourceType = KAVITA,
            occurredAtEpochMillis = journalDate("2025-01-02"),
        ))
        val sources = records.journalSources()
        val order = listOf(GRIMMORY, KAVITA, BOOKORBIT)
        val choice = sources.available(JournalSourceChoice.initial(null, GRIMMORY))
        val snapshot = records.forJournalSource(choice, computer)
        val display = JournalDisplay(snapshot, sources, choice, records.firstJournalAtEpochMillis())
        var selected = choice
        val tabs = display.tabs(order) { selected = it }
        assertEquals(listOf("All", "Grimmory", "Kavita", "BookOrbit"), tabs.map { it.text })
        assertEquals("Grimmory", tabs.single { it.selected }.text)
        assertEquals(journalDate("2025-01-02"), display.firstAt)
        assertCounts(snapshot, 1)
        tabs.first().onClick()
        assertEquals(JournalSourceChoice.All, selected)
        assertCounts(records.forJournalSource(selected, computer), 2)
    }

    @Test
    fun `remembered All and missing server never follow the rail`() {
        val sources = raw.journalSources()
        val all = JournalSourceChoice.All
        val grimmory = JournalSourceChoice(GRIMMORY)
        assertEquals(grimmory, sources.available(JournalSourceChoice.initial(null, GRIMMORY)))
        assertEquals(all, sources.available(JournalSourceChoice.initial(null, KAVITA)))
        assertEquals(all, sources.available(JournalSourceChoice.initial(all, GRIMMORY)))
        assertEquals(grimmory, sources.available(JournalSourceChoice.initial(grimmory, BOOKORBIT)))
        assertEquals(all, sources.available(JournalSourceChoice.initial(JournalSourceChoice(KAVITA), GRIMMORY)))
        val saved = JournalSourceChoice.initial(grimmory, BOOKORBIT)
        val removed = raw.copy(sessions = sessions.drop(1), events = raw.events.drop(1), entries = raw.entries.drop(1))
        assertEquals(all, removed.journalSources().available(saved))
        assertEquals(grimmory, sources.available(saved))
        assertEquals(all, JournalSourceChoice.fromKey(all.key))
        assertEquals(grimmory, JournalSourceChoice.fromKey(grimmory.key))
        assertNull(JournalSourceChoice.fromKey(null))
    }

    @Test
    fun `only ambiguous rows but every book header names the server in All`() {
        val books = raw.forJournalSource(JournalSourceChoice.All, computer).itemSummaries
        val a = books.first()
        val b = books.last()
        fun labels(title: String) = journalSourceLabels(
            listOf(a, b.copy(item = b.item.copy(itemTitle = title))), JournalSourceChoice.All,
        )
        val same = labels("  THE CROSSING ")
        assertEquals("Grimmory", same.rows[a.item.itemId])
        assertEquals("BookOrbit", same.rows[b.item.itemId])
        val different = labels("The Bridge")
        assertTrue(different.rows.isEmpty())
        assertEquals("Grimmory", different.header(a))
        val one = journalSourceLabels(books, JournalSourceChoice(GRIMMORY))
        assertTrue(one.rows.isEmpty())
        assertNull(one.header(a))
        assertNull(journalSourceLabels(listOf(a), JournalSourceChoice.All).header(a))
        val other = a.copy(item = a.item.copy(itemId = "other"))
        assertTrue(journalSourceLabels(listOf(a, other, b.copy(item = b.item.copy(itemTitle = "Elsewhere"))), JournalSourceChoice.All)
            .rows.isEmpty())
    }

    @Test
    fun `the issue is part of the title`() {
        fun labels(issue: String): JournalSourceLabels {
            val books = raw.forJournalSource(JournalSourceChoice.All, computer).itemSummaries.mapIndexed { index, book ->
                book.copy(item = book.item.copy(itemKind = ReadableItemKind.COMIC, itemSecondaryText = if (index == 0) "#2" else issue))
            }
            return journalSourceLabels(books, JournalSourceChoice.All)
        }
        assertTrue(labels("#3").rows.isEmpty())
        assertEquals(2, labels("#2").rows.size)
    }

    @Test
    fun `finished lists use retained ids even after the books left the catalogue`() {
        val list = JournalFinishedList("list", "Both", now, now + FullHour, 2, 0, FullHour, emptyList(), sessions.map { it.itemId })
        val other = list.copy(id = "other", itemIds = list.itemIds.takeLast(1))
        val lists = listOf(list, other)
        val choice = JournalSourceChoice(GRIMMORY)
        val one = raw.forJournalSource(choice, computer)
        val shown = lists.forJournalSource(choice, one).single()
        assertEquals(list.id, shown.id)
        assertEquals(30 * TestMinute, shown.readMillis)
        assertEquals(lists, lists.forJournalSource(JournalSourceChoice.All, raw))
        val marks = one.copy(sessions = emptyList())
        assertEquals(0L, lists.forJournalSource(choice, marks).single().readMillis)
        assertTrue(lists.forJournalSource(choice, JournalSnapshot()).isEmpty())
    }
}

class JournalSourceHeaderTest {
    @Test
    fun `compact height shares a line only with room for all names and both fitted switches`() {
        assertEquals(392, sharedSwitchWidth(true, 720, 328, 320, 488))
        assertEquals(488, sharedSwitchWidth(true, 960, 328, 320, 488))
        assertNull(sharedSwitchWidth(true, 647, 328, 320, 488))
        assertNull(sharedSwitchWidth(false, 960, 328, 320, 488))
        assertNull(sharedSwitchWidth(true, 720, null, 320, 488))
    }
}
