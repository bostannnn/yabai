package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.mark
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class FinishedBooksTest {
    @Test
    fun `it holds every source's finished books, the last one first, and one without a date after them`() {
        val items = listOf(
            book("local", SourceType.LOCAL),
            book("grimmory", SourceType.GRIMMORY),
            book("undated", SourceType.GRIMMORY),
            book("last screen", SourceType.LOCAL),
            book("reading", SourceType.LOCAL),
            book("new", SourceType.LOCAL),
        )
        val progress = mapOf(
            "local" to read(at = 10),
            "grimmory" to read(at = 30),
            "undated" to read(at = 0),
            // Read to its last screen and never marked: the library calls it finished too.
            "last screen" to ItemProgressSummary(label = "", fraction = 0.9995f, lastReadAtEpochMillis = 20),
            "reading" to ItemProgressSummary(label = "", fraction = 0.5f, lastReadAtEpochMillis = 40),
        )

        val list = finishedBooks(items, progress, nowEpochMillis = 100).list

        assertEquals(listOf("grimmory", "last screen", "local", "undated"), list.sortedEntries().map { it.itemId })
        assertEquals("Updates itself · 4", list.tileCaption(progress))
        assertFalse(list.isEditable)
        assertTrue(list.isBuiltFromRules)
        val books = list.books(items.associateBy(ReadableItem::id), progress)
        assertTrue(books.all(UserListBook::isFinished))
        assertNull(books.nextToRead())
        assertEquals("4 books", books.finishedSummaryLine())
    }

    @Test
    fun `a comic series is one entry, once its last issue is read`() {
        val saga = (1..3).map { issue("saga-$it", "Saga", "7") }
        val bone = (1..2).map { issue("bone-$it", "Bone", "8") }
        val novel = book("novel", SourceType.KAVITA)
        val items = saga + bone + novel
        val progress = mapOf(
            "saga-1" to read(at = 10),
            "saga-2" to read(at = 50),
            "saga-3" to read(at = 30),
            "bone-1" to read(at = 60),
            "novel" to read(at = 40),
        )

        val finished = finishedBooks(items, progress, nowEpochMillis = 100)

        assertEquals(listOf("kavita:series:1::7", "novel"), finished.list.sortedEntries().map { it.itemId })
        assertEquals("Saga", finished.seriesById.getValue("kavita:series:1::7").title)
        val books = finished.list.books(items.associateBy(ReadableItem::id) + finished.seriesById, progress)
        assertTrue(books.all(UserListBook::isFinished))
        assertNull(books.nextToRead())
        assertEquals("1 book · 1 series", books.finishedSummaryLine())
        assertEquals("1 series", books.take(1).finishedSummaryLine())
    }

    @Test
    fun `it says your stars, a series the average of its rated issues`() {
        val items = (1..3).map { issue("saga-$it", "Saga", "7") } + book("novel", SourceType.LOCAL)
        val finished = finishedBooks(items, items.associate { it.id to read(at = 1) }, nowEpochMillis = 100)

        val stars = finished.ratings(mapOf("saga-1" to 10, "saga-2" to 7, "novel" to 8)).mapValues { (_, rating) -> rating.mark }

        assertEquals("4 ★", stars["novel"])
        assertEquals("Avg 4.3 ★", stars["kavita:series:1::7"])
        assertTrue(finished.ratings(emptyMap()).isEmpty())
    }

    private fun read(at: Long) = ItemProgressSummary(label = "Finished", fraction = 1f, isFinished = true, lastReadAtEpochMillis = at)

    private fun book(id: String, source: SourceType) =
        ReadableItem(id = id, sourceType = source, libraryId = "1", title = id, format = FormatType.EPUB)

    private fun issue(id: String, series: String, seriesId: String) = ReadableItem(
        id = id,
        sourceType = SourceType.KAVITA,
        libraryId = "1",
        title = id,
        format = FormatType.CBZ,
        kind = ReadableItemKind.COMIC,
        remoteFileType = seriesId,
        comicMetadata = ComicMetadata(series = series),
    )
}
