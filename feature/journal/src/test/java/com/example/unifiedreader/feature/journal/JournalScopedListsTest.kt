package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType.BOOKORBIT
import com.example.unifiedreader.core.model.SourceType.GRIMMORY
import com.example.unifiedreader.core.model.remoteItemId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalScopedListsTest {
    private val first = journalDate("2026-11-02", 12)
    private val second = journalDate("2026-11-29", 12)
    private val finish = journalDate("2026-12-01", 12)
    private val choice = JournalSourceChoice(GRIMMORY)
    private val books = listOf(BOOKORBIT, GRIMMORY, GRIMMORY).mapIndexed { index, source ->
        ReadableItem(
            source.remoteItemId(index.toString()), source, "library", title = "Book $index", format = FormatType.EPUB,
            bookMetadata = BookMetadata(seriesName = listOf("Other", "Series", " series ")[index]),
        )
    }
    private val mixed = JournalFinishedList("list", "Three", first, finish, 3, 2, FullHour, books)
    private val records = JournalSnapshot(sessions = listOf(
        figureSession(first, 30, books[0].id).copy(sourceType = BOOKORBIT),
        figureSession(second, 30, books[1].id).copy(sourceType = GRIMMORY),
        figureSession(journalDate("2027-01-02"), 50, books[1].id).copy(sourceType = GRIMMORY),
    ))
    private val scoped = records.forJournalSource(choice, JournalStateComputer { finish })

    @Test
    fun mixedListChangesMonthWhenClosingServerIsFilteredOut() {
        val midnight = journalDate("2027-01-01")
        val across = figureSession(midnight - 10 * TestMinute, 30, books[1].id).copy(sourceType = GRIMMORY)
        val at = across.endedAtEpochMillis
        val event = figureEvent(at, JournalReadingEventType.FINISHED).copy(itemId = across.itemId, sourceType = GRIMMORY)
        // This session continues past the counted start, but ends before the actual finish.
        val earlier = figureSession(midnight - 35 * TestMinute, 30, books[0].id).copy(sourceType = BOOKORBIT)
        val snapshot = JournalSnapshot(sessions = listOf(earlier, across), events = listOf(event))
        val lists = listOf(mixed.copy(finishedAtEpochMillis = at))
        for (tab in listOf(JournalSourceChoice.All, choice, JournalSourceChoice(BOOKORBIT))) {
            val shown = lists.forJournalSource(tab, snapshot).single()
            assertEquals(across.startedAtEpochMillis, shown.finishedAtEpochMillis)
            assertEquals(if (tab.source == null) FullHour else 30 * TestMinute, shown.readMillis)
            assertEquals(books.filter { tab.source == null || it.sourceType == tab.source }, shown.books)
        }
    }

    @Test
    fun savedOverlapDoublesTimeInAll() {
        val session = figureSession(first, 30, books[1].id).copy(sourceType = GRIMMORY)
        val both = listOf(session, session.copy(id = "other-device"))
        val lists = listOf(mixed.copy(books = listOf(books[1]), itemIds = listOf(session.itemId), bookCount = 1))
        val complete = JournalSnapshot(sessions = both)
        for (tab in listOf(JournalSourceChoice.All, choice)) {
            assertEquals(30 * TestMinute, lists.forJournalSource(tab, complete).single().readMillis)
        }
        val incomplete = lists.single().copy(readMillis = FullHour + TestMinute)
        assertSame(incomplete, listOf(incomplete).forJournalSource(JournalSourceChoice.All, complete).single())
        for (remaining in listOf(both.take(1), emptyList())) {
            val partial = JournalSnapshot(sessions = remaining)
            assertSame(lists.single(), lists.forJournalSource(JournalSourceChoice.All, partial).single())
        }
    }

    @Test
    fun `source counts its members and series but only time through completion`() {
        val lists = listOf(mixed)
        val list = lists.forJournalSource(choice, scoped).single()
        assertEquals(second, list.startedAtEpochMillis)
        assertEquals(3L, list.days())
        assertEquals(finish, list.finishedAtEpochMillis)
        assertEquals(30 * TestMinute, list.readMillis)
        assertEquals(2, list.bookCount)
        assertEquals(1, list.seriesCount)
        assertEquals(books.drop(1), list.books)
        assertEquals(mixed.itemIds.drop(1), list.itemIds)
        assertSame(mixed, lists.forJournalSource(JournalSourceChoice.All, records).single())
    }

    @Test
    fun `reading after completion cannot qualify a list and a straddling session is clipped`() {
        val late = scoped.copy(sessions = scoped.sessions.filter { it.startedAtEpochMillis > finish })
        assertTrue(listOf(mixed).forJournalSource(choice, late).isEmpty())
        val across = figureSession(finish - 10 * TestMinute, 30, books[1].id).copy(sourceType = GRIMMORY)
        val clipped = late.copy(sessions = late.sessions + across)
        assertEquals(10 * TestMinute, listOf(mixed).forJournalSource(choice, clipped).single().readMillis)
    }

    @Test
    fun `completion alone keeps the panel in an otherwise empty month`() {
        val overview = computePeriodOverview(scoped, JournalPeriod.MONTH, finish)
        assertTrue(overview.isEmpty)
        val page = JournalPage(
            overview, JournalHistory(scoped), JournalCovers({ _, _ -> null }, { _, _ -> }),
            listOf(mixed).forJournalSource(choice, scoped), { _, _ -> }, JournalPageActions({}, {}),
        )
        assertFalse(page.isEmpty)
        assertEquals(setOf(JournalSlot.Lists), page.slots)
    }

    @Test
    fun laterReadExcluded() {
        val id = books[1].id
        val across = figureSession(finish - 10 * TestMinute, 30, id).copy(sourceType = GRIMMORY)
        val restart = figureSession(finish + 5 * TestMinute, 20, id).copy(sourceType = GRIMMORY)
        val event = figureEvent(finish, JournalReadingEventType.FINISHED).copy(itemId = id, sourceType = GRIMMORY)
        val snapshot = JournalSnapshot(sessions = listOf(across, restart), events = listOf(event))
        assertEquals(10 * TestMinute, listOf(mixed).forJournalSource(choice, snapshot).single().readMillis)
        assertSame(mixed, listOf(mixed).forJournalSource(JournalSourceChoice.All, snapshot).single())
    }

    @Test
    fun `finished list readiness is independent of the books loading indicator`() {
        val history = JournalHistory(JournalSnapshot())
        val overview = computePeriodOverview(history.snapshot, JournalPeriod.MONTH, finish)
        fun page(lists: List<JournalFinishedList>?) = JournalPage(
            overview, history, JournalCovers({ _, _ -> null }, { _, _ -> }),
            lists, { _, _ -> }, JournalPageActions({}, {}),
        )
        val pending = page(null)
        assertFalse(pending.loading)
        assertTrue(pending.panelsLoading)
        assertFalse(page(emptyList()).panelsLoading)
        val ready = page(listOf(mixed))
        assertFalse(ready.panelsLoading)
        assertTrue(JournalSlot.Lists in ready.slots)
    }

    @Test
    fun completionOrder() {
        val midnight = journalDate("2027-01-01")
        val a = figureSession(midnight - 10 * TestMinute, 30, "a")
        val b = figureSession(midnight, 15, "b")
        val at = midnight + 10 * TestMinute
        val event = figureEvent(at, JournalReadingEventType.FINISHED).copy(itemId = "a")
        val snapshot = JournalSnapshot(sessions = listOf(b, a))
        for (ids in listOf(listOf("a", "b"), listOf("b", "a"))) {
            val lists = listOf(mixed.copy(finishedAtEpochMillis = at, itemIds = ids, books = emptyList()))
            fun shown(data: JournalSnapshot) = lists.forJournalSource(JournalSourceChoice.All, data).single()
            assertEquals(at, shown(snapshot).finishedAtEpochMillis)
            assertEquals(a.startedAtEpochMillis, shown(snapshot.copy(events = listOf(event))).finishedAtEpochMillis)
            assertEquals(at, shown(snapshot.copy(events = listOf(event.copy(itemId = "b")))).finishedAtEpochMillis)
        }
    }

    @Test
    fun overnightReread() {
        val midnight = journalDate("2027-01-01")
        val at = midnight + 10 * TestMinute
        val across = figureSession(midnight - 10 * TestMinute, 30, books[1].id).copy(sourceType = GRIMMORY)
        val restart = figureSession(at + 5 * TestMinute, 20, books[1].id).copy(sourceType = GRIMMORY)
        val event = figureEvent(at, JournalReadingEventType.FINISHED).copy(itemId = across.itemId, sourceType = GRIMMORY)
        val snapshot = JournalSnapshot(sessions = listOf(restart, across), events = listOf(event))
        val lists = listOf(mixed.copy(finishedAtEpochMillis = at, readMillis = 0L))
        for (tab in listOf(choice, JournalSourceChoice.All)) {
            val shown = lists.forJournalSource(tab, snapshot).single()
            assertEquals(30 * TestMinute, shown.readMillis)
            assertEquals(across.startedAtEpochMillis, shown.finishedAtEpochMillis)
        }
    }
}
