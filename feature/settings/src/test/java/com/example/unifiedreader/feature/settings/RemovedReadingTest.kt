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
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class RemovedReadingTest {
    private val id = "grimmory:item:4"
    private val gone = List(2) { SyncSettingsGoneItem(id, "Book", "Grimmory", "Reading session") }

    @Test
    fun `only the selected server's missing books can be discarded`() {
        val place = gone.first().copy(artifactLabel = "Progress", revision = "place")
        val kavita = place.copy(bookKey = "kavita:item:4", sourceLabel = "Kavita")
        val orbit = place.copy(bookKey = "bookorbit:item:4", sourceLabel = "BookOrbit")
        val state = SyncSettingsUiState(goneItems = listOf(place, kavita, orbit))
        assertEquals(setOf(id, kavita.bookKey), state.discardableBooks().keys)
        val page = SettingsPage.SourceDetail(SourceType.KAVITA, SourceTopic.SyncStatus)
        assertEquals(mapOf(kavita.bookKey to listOf(kavita)), state.forSyncPage(page).discardableBooks())
        assertTrue(state.copy(readingReady = false).discardableBooks().isEmpty())
        assertTrue(SyncSettingsUiState(goneItems = gone).discardableBooks().isEmpty())
    }

    @Test
    fun `only removed books awaiting a full sync show the Discard hint`() {
        val state = SyncSettingsUiState(goneItems = gone, discardReading = { _, _ -> })
        val hint = "Run Sync now on the server's page to make Discard available."
        assertEquals(hint, state.discardSyncHint())
        assertNull(state.copy(discardReading = null).discardSyncHint())
        assertNull(state.copy(readingReady = false).discardSyncHint())
        assertNull(state.copy(goneItems = emptyList()).discardSyncHint())
        val orbit = gone.first().copy(bookKey = "bookorbit:item:4", sourceLabel = "BookOrbit")
        assertNull(state.copy(goneItems = listOf(orbit)).discardSyncHint())

        val ready = gone.first().copy(bookKey = "kavita:item:4", sourceLabel = "Kavita", revision = "session")
        val mixed = state.copy(goneItems = gone + ready)
        assertEquals(hint, mixed.discardSyncHint())
        val page = SettingsPage.SourceDetail(SourceType.KAVITA, SourceTopic.SyncStatus)
        assertNull(mixed.forSyncPage(page).discardSyncHint())
    }

    @Test
    fun `waiting and failed uploads for a book still present have no Discard`() {
        val rows = listOf("Queued", "Failed").map {
            SyncSettingsItemRow("Book", artifactLabel = "Progress", stateLabel = it, itemId = id, revision = it)
        }
        val group = SyncSettingsSourceGroup("Grimmory", "Online", 1, 1, items = rows, sourceType = SourceType.GRIMMORY)
        assertTrue(SyncSettingsUiState(2, 1, 1, listOf(group)).discardableBooks().isEmpty())
    }

    @Test
    fun `confirmation names just the unsent changes for the displayed title`() {
        val session = gone.first()
        val place = session.copy(artifactLabel = "Progress")
        val review = session.copy(artifactLabel = "Rating or review")
        assertEquals(
            "River crossing · Grimmory\n\nThis cancels the unsent rating or review upload. " +
                "A later sync may replace or remove it on this device.",
            listOf(review).discardMessage("River crossing"),
        )
        val message = (gone + place + review).discardMessage("River crossing")
        assertTrue("River crossing" in message && "Grimmory" in message)
        assertTrue("place" in message && "rating or review" in message && "reading time" in message)
        val onlyPlace = listOf(place).discardMessage(place.title)
        assertTrue("place" in onlyPlace && "rating" !in onlyPlace && "time" !in onlyPlace)
    }

    @Test
    fun `two removed sessions need one choice and never earn a green tick`() {
        val state = SyncSettingsUiState(goneItems = gone)
        assertEquals("1 book needs your choice", state.uploadLabel(SourceType.GRIMMORY))
        val source = RemoteSourceConnectionUiState(SourceType.GRIMMORY, hasStoredSession = true)
        val row = remoteSourceHubStatus(source, SourceConnectivityState.Online, null, uploads = state)
        assertEquals("Connected · 1 book needs your choice", row.label)
        assertEquals("1 book needs your choice", state.headerLabel())
        assertEquals("1 book needs your choice", state.detailLabel())
        assertEquals("Up to date", SyncSettingsUiState().headerLabel())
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
