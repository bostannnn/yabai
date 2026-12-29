package com.example.unifiedreader.feature.downloads

import android.net.Uri
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.DownloadQueueEntryEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import java.io.File
import java.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class UnknownDownloadSourceTest {
    @get:Rule val folder = TemporaryFolder()
    private lateinit var database: UnifiedReaderDatabase
    private lateinit var store: RoomDownloadQueueStore

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        store = RoomDownloadQueueStore(database.downloadQueueDao(), ioDispatcher = Dispatchers.Unconfined)
    }

    @After
    fun tearDown() = database.close()

    @Test
    fun `known entries round trip and unknown outer or nested sources hide the whole batch`() {
        SourceType.entries.forEach { source ->
            DownloadEntryStatus.entries.forEach { status ->
                val entry = entry(source.name, source, status)
                val row = entry.toEntity()
                assertEquals(entry, row.toDomainOrNull())
                assertNull(row.copy(sourceType = UNKNOWN).toDomainOrNull())
                assertNull(row.withUnknownAction().toDomainOrNull())
                val legacy = row.copy(actionItemsEncoded = row.actionItemsEncoded.split('|').take(9).joinToString("|"))
                val legacyEntry = entry.copy(actionItems = entry.actionItems.map { item ->
                    item.copy(coverUrl = null, comicSeries = null, comicIssueTitle = null, comicVolume = null, comicIssueNumber = null)
                })
                assertEquals(legacyEntry, legacy.toDomainOrNull())
                assertNull(legacy.withUnknownAction().toDomainOrNull())
            }
        }
    }

    @Test
    fun `observed lists and button counts exclude unknown batches without losing stored rows`() = runTest {
        val hidden = seedHiddenEntries()
        val running = entry("running", SourceType.KAVITA, DownloadEntryStatus.Running).copy(completedItemIds = emptySet())
        val complete = entry("complete", SourceType.GRIMMORY, DownloadEntryStatus.Completed)
        store.putEntry(running)
        store.putEntry(complete)

        val snapshot = store.observeEntries().first()
        assertEquals(setOf(running, complete), snapshot.entries.toSet())
        assertEquals(setOf(running, complete), store.getEntries().toSet())
        assertEquals(1, snapshot.buttonState.activeCount)
        assertEquals(0.5f, snapshot.buttonState.progress)
        assertEquals(listOf(complete), snapshot.completedEntries)
        assertTrue(snapshot.failedEntries.isEmpty())
        hidden.forEach { assertNull(store.getEntry(it.id)) }
        assertEquals(hidden.size + 2, database.downloadQueueDao().getAll().size)
    }

    @Test
    fun `hidden rows and files survive scheduling worker retry remove and clear completed`() = runTest {
        val hidden = seedHiddenEntries()
        val files = hidden.associate { it.selectedItemId to folder.newFile(it.id).apply { writeText(it.id) } }
        val known = entry("known", SourceType.GRIMMORY, DownloadEntryStatus.Canceled)
        val knownFile = folder.newFile("known").apply { writeText("known") }
        store.putEntry(known)
        val scheduled = mutableListOf<String>()
        val source = GuardDownloadDataSource(files + (known.selectedItemId to knownFile))
        val controller = RemoteDownloadQueueController(
            store, object : DownloadWorkScheduler {
                override suspend fun scheduleEntry(entryId: String) { scheduled += entryId }
                override fun cancelEntry(entryId: String) = Unit
            }, listOf(source), ioDispatcher = Dispatchers.Unconfined,
        )
        val worker = RemoteDownloadWorkerRunner(store, listOf(source), emptyList())

        assertEquals(0, controller.ensureScheduled())
        assertTrue(controller.waitingSourceTypes().isEmpty())
        hidden.forEach { row ->
            assertEquals(RemoteDownloadWorkerOutcome.Success, worker.runEntry(row.id))
            controller.retry(row.id)
            assertFalse(controller.remove(row.id))
        }
        assertTrue(scheduled.isEmpty())
        assertTrue(controller.remove(known.id))
        assertFalse(knownFile.exists())
        store.putEntry(known.copy(id = "clear-known"))
        assertEquals(1, controller.clearCompleted())
        assertEquals(hidden.toSet(), database.downloadQueueDao().getAll().toSet())
        files.forEach { (_, file) -> assertEquals(file.name, file.readText()) }
    }

    private fun seedHiddenEntries(): List<DownloadQueueEntryEntity> = DownloadEntryStatus.entries.flatMap { status ->
        val outer = entry("outer-$status", SourceType.GRIMMORY, status).toEntity().copy(sourceType = UNKNOWN)
        val nested = entry("nested-$status", SourceType.GRIMMORY, status).toEntity().withUnknownAction()
        listOf(outer, nested).onEach(database.downloadQueueDao()::insertOrReplace)
    }
}

private const val UNKNOWN = "FUTURE_SERVER"

private fun DownloadQueueEntryEntity.withUnknownAction(): DownloadQueueEntryEntity {
    val fields = actionItemsEncoded.split('|').toMutableList()
    fields[1] = Base64.getUrlEncoder().withoutPadding().encodeToString(UNKNOWN.toByteArray(Charsets.UTF_8))
    // Include a known action too: rejecting only the unknown action would expose a partial batch.
    return copy(actionItemsEncoded = "$actionItemsEncoded\n${fields.joinToString("|")}")
}

private fun entry(id: String, source: SourceType, status: DownloadEntryStatus): DownloadEntry = DownloadEntry(
    id = id, selectedItemId = "$id:item", selectedItemTitle = "Book", sourceType = source,
    actionItems = listOf(QueuedDownloadItem(
        id = "$id:item", sourceType = source, libraryId = "library", remoteId = "1", remoteFileId = "file",
        remoteFileType = "EPUB", title = "Book", formatName = "EPUB", pageCount = 100,
        coverUrl = "cover", comicSeries = "Series", comicIssueTitle = "Issue", comicVolume = "Volume", comicIssueNumber = "1",
    )),
    trackedItemIds = setOf("$id:item"), completedItemIds = setOf("$id:item"), status = status,
    currentItemId = "$id:item", currentItemTitle = "Book", errorMessage = "Kept message",
    createdAtEpochMillis = 1L, updatedAtEpochMillis = 2L, completedAtEpochMillis = 2L,
)

private class GuardDownloadDataSource(private val files: Map<String, File>) : RemoteItemDownloadDataSource {
    override val sourceType = SourceType.GRIMMORY
    override fun storedDocumentUri(item: ReadableItem): Uri? = files[item.id]?.let(Uri::fromFile)
    override suspend fun downloadToLocalStorage(item: ReadableItem): Uri? = error("Unexpected download: ${item.id}")
    override suspend fun storedDocumentItemIds(items: List<ReadableItem>): Set<String> = files.keys
    override suspend fun deleteStoredDocument(item: ReadableItem): Boolean = checkNotNull(files[item.id]).delete()
}
