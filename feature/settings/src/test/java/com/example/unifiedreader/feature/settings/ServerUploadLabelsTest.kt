package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import java.util.Calendar
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ServerUploadLabelsTest {
    private val servers = listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT)
    private val entry = ItemJournalEntry(
        "bookorbit:item:42", SourceType.BOOKORBIT, "library", "Book", null, ReadableItemKind.BOOK,
        FormatType.EPUB, 4, "Already reviewed", 1L, 2L,
    )

    @Test
    fun `the hub and the server name choices first and do not double count failed uploads`() {
        servers.forEach { source ->
            val missing = SyncSettingsGoneItem("${source.name.lowercase()}:item:2", "Book", source.displayName(), "Progress")
            val state = uploads(source, queued = 2, failed = 1).copy(goneItems = listOf(missing, missing.copy(artifactLabel = "Review")))
            val label = "1 book needs your choice · 1 reading upload failed · 2 reading updates waiting"
            assertEquals(label, state.uploadLabel(source))
            val connection = RemoteSourceConnectionUiState(source, hasStoredSession = true)
            assertEquals(
                "Connected · $label",
                remoteSourceHubStatus(connection, SourceConnectivityState.Online, null, uploads = state).label,
            )
        }
    }

    @Test
    fun `a server link keeps only its own books while the hub names every affected server`() {
        val kavita = SyncSettingsGoneItem("kavita:item:42", "A", "Kavita", "Progress")
        val grimmory = SyncSettingsGoneItem("grimmory:item:42", "B", "Grimmory", "Review")
        val orbit = AdditionalUploads(
            SourceType.BOOKORBIT, setOf("bookorbit:item:42"), listOf(ListUpload("list", "Shelf", true)),
            highlights = listOf(UploadRecord("bookorbit:item:42", "mark")),
        )
        val state = SyncSettingsUiState(
            pendingCount = 3, queuedCount = 2, failedCount = 1,
            sourceGroups = uploads(SourceType.KAVITA, 2, 0).sourceGroups + uploads(SourceType.GRIMMORY, 0, 1).sourceGroups,
            goneItems = listOf(kavita, kavita.copy(artifactLabel = "Review"), grimmory),
        ).withAdditionalUploads(orbit)
        val link = SettingsPage.SourceDetail(SourceType.KAVITA, SourceTopic.SyncStatus)
        val shown = state.forSyncPage(link)
        assertEquals(SourceType.KAVITA, shown.sourceGroups.single().sourceType)
        assertEquals(2, shown.pendingCount)
        assertEquals(0, shown.failedCount)
        assertEquals("3 waiting", shown.headerLabel())
        assertNull(shown.additional)
        assertEquals(kavita.bookKey, shown.goneRows().single().itemId)
        var kept = emptySet<String>()
        val keep = state.keepReadingAction(link) { kept = it }
        keep()
        assertEquals(setOf(kavita.bookKey), kept)

        val all = state.forSyncPage(SettingsPage.SyncStatus)
        assertEquals(3, all.goneBookCount)
        val removed = all.goneItems.filter { it.isRemovedReading() }
        assertEquals("Keep on this device · 2 books from Kavita and Grimmory", removed.keepLabel())
        state.keepReadingAction(SettingsPage.SyncStatus) { kept = it }.invoke()
        assertEquals(setOf(kavita.bookKey, grimmory.bookKey), kept)
        val orbitPage = state.forSyncPage(SettingsPage.SourceDetail(SourceType.BOOKORBIT, SourceTopic.SyncStatus))
        assertEquals(1, orbitPage.failedCount)
        assertEquals(1, orbitPage.pendingCount)
        assertEquals("Keep on this device · 1 book from BookOrbit", orbitPage.goneItems.keepLabel())
    }

    @Test
    fun `empty and other server queues do not add a row`() {
        assertNull(SyncSettingsUiState().uploadLabel(SourceType.KAVITA))
        assertNull(uploads(SourceType.KAVITA, 1, 0).copy(readingReady = false).uploadLabel(SourceType.KAVITA))
        val failed = uploads(SourceType.GRIMMORY, queued = 0, failed = 2)
        assertNull(failed.uploadLabel(SourceType.KAVITA))
        assertEquals("2 reading uploads failed", failed.uploadLabel(SourceType.GRIMMORY))
        assertEquals("1 reading update waiting", uploads(SourceType.KAVITA, 1, 0).uploadLabel(SourceType.KAVITA))
    }

    @Test
    fun `an unrecognised book ID is not assigned to a different connected server`() {
        val missing = SyncSettingsGoneItem("legacy", "Book", "Grimmory", "Progress")
        val state = SyncSettingsUiState(goneItems = listOf(missing))
            .withAdditionalUploads(AdditionalUploads(SourceType.BOOKORBIT, emptySet(), emptyList()))
        assertNull(state.uploadLabel(SourceType.BOOKORBIT))
        assertEquals("1 book needs your choice", state.uploadLabel(SourceType.GRIMMORY))
    }

    @Test
    fun `back from reading progress sync remembers the opening server even after restore`() {
        servers.forEach { source ->
            val page = SettingsPage.SourceDetail(source, SourceTopic.SyncStatus)
            assertEquals(SettingsPage.SyncStatus.title, page.title)
            assertEquals(SettingsPage.Source(source), SettingsPage.fromKey(page.key)?.parent)
        }
        assertNull(SettingsPage.SyncStatus.parent)
    }

    @Test
    fun `a value on file does not prove which Journal field was edited`() {
        assertEquals("Rating or review", journalUploadLabel(null))
        servers.forEach { assertEquals("Rating or review", journalUploadLabel(entry.copy(sourceType = it))) }
        assertEquals("Rating", journalUploadLabel(entry.copy(remoteEntryId = "pending:2", remoteReviewNoteId = "42")))
        assertEquals("Review", journalUploadLabel(entry.copy(remoteEntryId = "42", reviewText = "")))
        assertEquals("Rating and review", journalUploadLabel(entry.copy(remoteEntryId = "pending:2:0", rating = null)))
    }

    @Test
    fun `a reading event in the Journal queue is not an edit to a rating or review`() {
        val event = JournalReadingEvent(
            "event", entry.itemId, entry.sourceType, entry.libraryId, entry.itemTitle, null, entry.itemKind, entry.format,
            JournalReadingEventType.FINISHED, null, null, null, null, null, 2L,
        )
        assertEquals("Reading status", journalUploadLabel(event))
    }

    @Test
    fun `a long queue expands past six grouped rows without losing the last book`() {
        val group = uploads(SourceType.GRIMMORY, 8, 0).sourceGroups.single()
        val rows = group.copy(items = group.items + group.items.first()).queueRows()
        assertEquals(6, rows.visibleQueueRows(expanded = false).size)
        assertEquals(8, rows.visibleQueueRows(expanded = true).size)
        assertEquals("Book 7", rows.visibleQueueRows(expanded = true).last().title)
    }

    @Test
    fun `catalogue records include individual issues and use grouped digits`() {
        val comic = ReadableItem("issue", SourceType.BOOKORBIT, "library", title = "Series", format = FormatType.CBZ)
        val catalog = List(15_821) { comic.copy(id = "issue-$it") } + comic.copy(sourceType = SourceType.KAVITA)
        assertEquals("0 items", catalogItemLabel(SourceType.GRIMMORY, catalog))
        assertEquals("1 item", catalogItemLabel(SourceType.KAVITA, catalog))
        assertEquals("15,821 items", catalogItemLabel(SourceType.BOOKORBIT, catalog))
    }

    @Test
    fun `BookOrbit identifies the full sync even after a later refresh`() {
        val full = Calendar.getInstance().apply { set(2026, Calendar.DECEMBER, 31, 19, 21) }.timeInMillis
        val later = full + 60_000L
        val connection = RemoteSourceConnectionUiState(SourceType.BOOKORBIT, hasStoredSession = true, lastFullSyncAt = full)
        assertEquals("Full sync 19:21", remoteSourceHubStatus(connection, SourceConnectivityState.Online, later, later).label)
    }

    private fun uploads(source: SourceType, queued: Int, failed: Int): SyncSettingsUiState {
        val items = List(queued + failed) { index ->
            SyncSettingsItemRow("Book $index", artifactLabel = "Progress", stateLabel = if (index < queued) "Queued" else "Failed")
        }
        val group = SyncSettingsSourceGroup(source.displayName(), "Online", queued, failed, items = items, sourceType = source)
        return SyncSettingsUiState(queued + failed, queued, failed, sourceGroups = listOf(group))
    }
}
