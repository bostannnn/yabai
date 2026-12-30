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
}
