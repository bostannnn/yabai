package com.example.unifiedreader.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Test

class JournalReadingPaceTest {
    @Test
    fun `time left follows the pace of the sessions that moved forward`() {
        // 20 minutes for the first 40%: the remaining 50% after 50% should take 25.
        val snapshot = JournalSnapshot(
            sessions = listOf(
                session(minutes = 12, from = 0.0, to = 0.25),
                session(minutes = 8, from = 0.25, to = 0.4),
                // Went back to check something: says nothing about pace.
                session(minutes = 3, from = 0.4, to = 0.3),
                // Another book.
                session(minutes = 30, from = 0.0, to = 0.1, itemId = "other"),
                // No positions saved.
                session(minutes = 10, from = null, to = 0.5),
            ),
        )

        assertEquals(25 * Minute, snapshot.readingTimeLeftMillis("book", fraction = 0.5f))
    }

    @Test
    fun `no estimate until there is enough reading to go on`() {
        assertNull(JournalSnapshot(sessions = listOf(session(minutes = 4, from = 0.0, to = 0.2))).readingTimeLeftMillis("book", 0.2f))
        assertNull(JournalSnapshot(sessions = listOf(session(minutes = 10, from = 0.0, to = 0.01))).readingTimeLeftMillis("book", 0.01f))
        assertNull(JournalSnapshot().readingTimeLeftMillis("book", 0.3f))
    }

    @Test
    fun `no estimate once the book is done`() {
        val snapshot = JournalSnapshot(sessions = listOf(session(minutes = 20, from = 0.0, to = 1.0)))

        assertNull(snapshot.readingTimeLeftMillis("book", fraction = 1f))
    }

    @Test
    fun `five minutes and two percent are inclusive across sessions`() {
        val first = session(minutes = 2, from = 0.0, to = 0.01)
        val second = session(minutes = 3, from = 0.01, to = 0.02)
        fun estimate(last: JournalReadingSession, fraction: Float = 0.5f) =
            JournalSnapshot(sessions = listOf(first, last)).readingTimeLeftMillis("book", fraction)

        assertEquals(7_500_000L, estimate(second))
        assertNull(estimate(second.copy(durationMillis = second.durationMillis - 1)))
        assertNull(estimate(second.copy(toPercent = 0.019999)))
        // 0.9f is just below 90%. Keep the original Float value through the Double calculation.
        assertEquals(3_000_001L, estimate(second.copy(durationMillis = 8 * Minute), 0.9f))
    }

    @Test
    fun `only positive forward sessions count and half milliseconds round up at the end`() {
        val row = session(minutes = 5, from = 0.0, to = 0.5).copy(durationMillis = 300_001L)
        val snapshot = JournalSnapshot(
            sessions = listOf(
                row, row.copy(durationMillis = 0L), row.copy(durationMillis = -1L),
                row.copy(toPercent = null), row.copy(toPercent = 0.0),
            ),
        )

        assertEquals(450_002L, snapshot.readingTimeLeftMillis("book", 0.25f))
        assertEquals(600_002L, snapshot.readingTimeLeftMillis("book", -1f))
    }

    @Test
    fun `a finished book skips the session scan`() {
        val unread = object : AbstractList<JournalReadingSession>() {
            override val size = 1
            override fun get(index: Int): JournalReadingSession = error("Unexpected session read")
        }
        val snapshot = JournalSnapshot(sessions = unread)
        assertNull(snapshot.readingTimeLeftMillis("book", 1f))
        assertNull(snapshot.readingTimeLeftMillis("book", 1.1f))
    }

    @Test
    fun `a NaN position reaches rounding in the snapshot estimate`() {
        val snapshot = JournalSnapshot(sessions = listOf(session(minutes = 5, from = 0.0, to = Double.NaN)))
        assertThrows(IllegalArgumentException::class.java) { snapshot.readingTimeLeftMillis("book", 0.5f) }
    }

    private fun session(
        minutes: Long,
        from: Double?,
        to: Double?,
        itemId: String = "book",
    ) = JournalReadingSession(
        id = "$itemId-$minutes-$from-$to",
        itemId = itemId,
        sourceType = SourceType.LOCAL,
        libraryId = "local",
        itemTitle = "Glass Meridian",
        coverUrl = null,
        itemKind = ReadableItemKind.BOOK,
        format = FormatType.EPUB,
        mediaType = JournalMediaType.BOOK,
        startedAtEpochMillis = 0L,
        endedAtEpochMillis = minutes * Minute,
        durationMillis = minutes * Minute,
        fromPercent = from,
        toPercent = to,
        fromPage = null,
        toPage = null,
        pageCount = null,
    )

    private companion object {
        const val Minute = 60_000L
    }
}
