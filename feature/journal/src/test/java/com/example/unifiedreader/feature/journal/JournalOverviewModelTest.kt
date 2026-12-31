package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.feature.journal.JournalTestData.day
import com.example.unifiedreader.feature.journal.JournalTestData.epochMillis
import com.example.unifiedreader.feature.journal.JournalTestData.event
import com.example.unifiedreader.feature.journal.JournalTestData.overview
import com.example.unifiedreader.feature.journal.JournalTestData.row
import com.example.unifiedreader.feature.journal.JournalTestData.session
import com.example.unifiedreader.feature.journal.JournalTestData.summary
import java.util.Calendar
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class JournalOverviewModelTest {

    @Test
    fun `a day weighs its minutes, and a day with reading but no time still shows`() {
        assertEquals(2, day(5, pages = 900, events = 1).copy(readingMillis = 90_000L).heatValue)
        assertEquals(1, day(5, pages = 0, events = 1).heatValue)
        assertEquals(0, day(5, pages = 0, events = 0).heatValue)
        // Marked as read on a server: finishes and no time are not a day read, with time they are.
        assertEquals(0, day(5, pages = 930, events = 3, finished = 3).heatValue)
        assertEquals(1, day(5, pages = 930, events = 4, finished = 3).heatValue)
        assertEquals(1, day(5, pages = 930, events = 3, finished = 3).copy(readingMillis = 30_000L).heatValue)
    }

    @Test
    fun `the longest run counts consecutive days and keeps the first of a tie`() {
        val days = listOf(day(17), day(18), day(21), day(22), day(23), day(26), day(27), day(28))
        val run = longestReadingRun(days)!!
        assertEquals(3, run.length)
        assertEquals(21, run.first.dayOfMonth)
        assertEquals(23, run.last.dayOfMonth)
        assertEquals("21–23 Oct", run.rangeLabel())
    }

    @Test
    fun `a run crosses the end of a month`() {
        val days = listOf(day(30, month = Calendar.SEPTEMBER), day(1), day(2))
        val run = longestReadingRun(days)!!
        assertEquals(3, run.length)
        assertEquals("30 Sep – 2 Oct", run.rangeLabel())
    }

    @Test
    fun `a day label names the weekday`() {
        assertEquals("Saturday 17 October", day(17).longLabel())
    }

    @Test
    fun `a day lists what was read then, finished books first`() {
        val oct17 = epochMillis(2026, Calendar.OCTOBER, 17, hour = 20)
        val finished = summary("finished", events = listOf(event("finished", oct17, JournalReadingEventType.FINISHED, from = 10, to = 16)))
        val read = summary(
            "read",
            events = listOf(event("read", oct17 + 3_600_000L, JournalReadingEventType.CONTINUED, from = 1, to = 5)),
            sessions = listOf(session("read", oct17 + 3_000_000L, minutes = 4, sessionId = "read:session")),
        )
        val otherDay = summary("other", events = listOf(event("other", oct17 + 86_400_000L, JournalReadingEventType.CONTINUED)))
        val overview = overview(finished = listOf(finished), active = listOf(read, otherDay, finished))

        val entries = overview.dayEntries(day(17))

        assertEquals(listOf("finished", "read"), entries.map { it.summary.item.itemId })
        assertEquals("Finished 20:00 · 6 pages", entries[0].line())
        assertEquals("Read 21:00 · 4 pages · 4 min", entries[1].line())
        assertEquals("24 pages · 5 finished · 4 min", journalDaySummary(day(17, pages = 24, finished = 5).copy(readingMillis = 240_000L)))
    }

    @Test
    fun `one session crossing midnight reconciles with the calendar on each day`() {
        val midnight = epochMillis(2026, Calendar.OCTOBER, 18, hour = 0)
        val session = session("night", midnight + 300_000L, 15, sessionId = "night:session").copy(fromPage = 1, toPage = 11)
        val journal = overview(active = listOf(summary("night", sessions = listOf(session))))
        val first = journal.dayEntries(day(17)).single()
        assertEquals(0, journal.dayEntries(day(18)).size)
        assertEquals(900_000L, first.readingMillis)
        assertEquals(10, first.pages)
        assertEquals(JournalSessionWindow("23:50", "00:05"), first.window)
    }

    @Test
    fun `ratings group half stars toward the star below`() {
        assertEquals(5, journalRatingStarRow(10))
        assertEquals(4, journalRatingStarRow(9))
        assertEquals(4, journalRatingStarRow(8))
        assertEquals(1, journalRatingStarRow(1))

        val summary = journalRatingSummary(mapOf(10 to 2, 9 to 1, 7 to 1))!!
        assertEquals(listOf(2, 1, 1, 0, 0), summary.starCounts)
        assertEquals(4, summary.count)
        assertEquals("4.5", formatJournalAverage(summary.average))
        assertNull(journalRatingSummary(emptyMap()))
        assertNull(journalRatingSummary(mapOf(8 to 0)))
    }

    @Test
    fun `most read merges genres across books and comics and drops empty kinds`() {
        val sections = listOf(
            JournalFacetSection("Book genres", JournalMediaType.BOOK, JournalFacetType.GENRE, listOf(row("Fantasy", "b1"), row("Mystery", "b2"))),
            JournalFacetSection("Book authors", JournalMediaType.BOOK, JournalFacetType.AUTHOR, listOf(row("Mira Kalden", "b1", "b2"))),
            JournalFacetSection("Comic genres", JournalMediaType.COMIC, JournalFacetType.GENRE, listOf(row("Fantasy", "c1", "c2"))),
            JournalFacetSection("Comic tags", JournalMediaType.COMIC, JournalFacetType.TAG, emptyList()),
        )
        val media = mapOf("b1" to JournalMediaType.BOOK, "b2" to JournalMediaType.BOOK, "c1" to JournalMediaType.COMIC, "c2" to JournalMediaType.COMIC)

        val groups = journalMostReadGroups(sections, media)

        assertEquals(listOf("Authors", "Genres"), groups.map { it.title })
        val genres = groups[1].rows
        assertEquals(listOf("Fantasy", "Mystery"), genres.map { it.row.label })
        assertEquals("1 book, 2 comics", genres[0].countLabel)
        assertEquals("1 book", genres[1].countLabel)
        assertEquals("2 books", groups[0].rows.single().countLabel)
    }

    @Test
    fun `a period with nothing in it is empty`() {
        assertTrue(overview().isEmpty)
        assertFalse(overview(days = listOf(day(3))).isEmpty)
    }

    @Test
    fun `year months go four across on a tablet and three on a phone`() {
        assertEquals(4, journalYearMonthColumns(compact = false))
        assertEquals(3, journalYearMonthColumns(compact = true))
    }
}
