package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class RemovedReadingTest {
    private val id = "grimmory:item:4"
    private val session = SyncSettingsGoneItem(id, "Book", "Grimmory", "Reading session", "first")
    private val gone = listOf(session, session.copy(revision = "second"))

    @Test
    fun `two removed sessions need one choice and never earn a green tick`() {
        val state = SyncSettingsUiState(goneItems = gone)
        assertEquals(1, state.waitingFor(SourceType.GRIMMORY))
        val source = RemoteSourceConnectionUiState(SourceType.GRIMMORY, hasStoredSession = true)
        val row = remoteSourceHubStatus(source, SourceConnectivityState.Online, null, uploads = state)
        assertEquals("Connected · 1 change waiting", row.label)
        assertEquals("1 book needs your choice", state.headerLabel())
        assertEquals("1 book needs your choice", state.detailLabel())
        assertEquals("Up to date", SyncSettingsUiState().headerLabel())
    }

    @Test
    fun `confirmation keeps the displayed revisions separate from returning or newly edited books and Orbit`() {
        var received = emptyMap<String, List<Any>>()
        val orbit = session.copy(bookKey = "bookorbit:item:3", sourceLabel = "BookOrbit")
        val kavita = session.copy(bookKey = "kavita:item:5", sourceLabel = "Kavita")
        val state = SyncSettingsUiState(goneItems = gone + orbit + kavita, discardReading = { received = it })
        val confirmed = checkNotNull(state.removedDiscard())
        state.copy(goneItems = listOf(session.copy(revision = "new"))).removedDiscard()
        confirmed()
        assertEquals(mapOf(id to listOf("first", "second"), kavita.bookKey to listOf("first")), received)
    }

    @Test
    fun `a pending highlight uses the catalogue name and same title books stay separate`() {
        val book = ReadableItem("bookorbit:item:2351", SourceType.BOOKORBIT, "shelf", title = "2001",
            format = FormatType.EPUB, bookMetadata = BookMetadata(author = "Author"))
        val other = book.copy(id = "bookorbit:item:2352")
        val extra = AdditionalUploads(book.sourceType, emptySet(), emptyList(),
            highlights = listOf(UploadRecord(book.id, "a"), UploadRecord(other.id, "b")))
        val state = SyncSettingsUiState().withAdditionalUploads(extra)
        val rows = state.sourceGroups.single().queueRows(state.uploadBooks(listOf(book, other)))
        assertEquals(listOf(book.id, other.id), rows.map { it.itemId })
        assertTrue(rows.all { it.title == "2001" && "Author" in it.line })
        assertEquals("Book 2351", state.sourceGroups.single().queueRows().first().title)
    }

    @Test
    fun `two books called the same thing have separate session totals`() {
        val row = SyncSettingsItemRow("Same", artifactLabel = "Reading session", stateLabel = "Queued", itemId = id)
        val items = listOf(row, row, row.copy(itemId = "grimmory:item:6"))
        val rows = SyncSettingsSourceGroup("Grimmory", "Online", 3, 0, items = items).queueRows()
        assertEquals(listOf("2 reading sessions", "Reading session"), rows.map { it.line })
    }

    @Test
    fun `a removed book keeps a cover from earlier Journal history`() {
        val entry = ItemJournalEntry(id, SourceType.GRIMMORY, "library", "Book", "cover", ReadableItemKind.BOOK,
            FormatType.EPUB, null, "", null, 1L)
        val state = SyncSettingsUiState(goneItems = gone, journal = JournalSnapshot(entries = listOf(entry)))
        assertEquals("cover", state.uploadBooks(emptyList())[state.goneRows().single().itemId]?.coverUrl)
    }
}
