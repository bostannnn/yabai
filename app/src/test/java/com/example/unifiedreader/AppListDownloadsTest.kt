package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadEntry
import com.example.unifiedreader.feature.downloads.DownloadWorkScheduler
import com.example.unifiedreader.feature.downloads.RemoteDownloadQueueController
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class AppListDownloadsTest {
    private val store = TestDownloadQueueStore()
    private val asked = mutableSetOf<String>()
    private var reject: SourceType? = null
    private val scheduler = object : DownloadWorkScheduler {
        override suspend fun scheduleEntry(entryId: String) {
            if (checkNotNull(store.getEntry(entryId)).sourceType == reject) error("Schedule rejected")
        }

        override fun cancelEntry(entryId: String) = Unit
    }
    private val queue = RemoteDownloadQueueController(
        store, scheduler, listOf(
            FakeRemoteDownloadDataSource(SourceType.KAVITA, mutableSetOf("local")),
            FakeRemoteDownloadDataSource(SourceType.GRIMMORY),
        ),
    )
    private val first = sampleItem(id = "first", format = FormatType.EPUB)
    private val second = sampleItem(id = "second", format = FormatType.EPUB)
    private val other = sampleItem(id = "other", format = FormatType.EPUB).copy(sourceType = SourceType.GRIMMORY)

    private suspend fun keep(vararg books: ReadableItem, downloading: Set<String> = emptySet()) {
        queueListBooks(books.toList(), asked, downloading) { batch -> queue.enqueueBatch(batch, emptyList()) }
    }

    @Test
    fun `one batch per server marks only the files accepted by the queue`() = runBlocking {
        val active = sampleItem(id = "active", format = FormatType.EPUB)
        queue.enqueue(active, emptyList())
        keep(first, active, other, second, sampleItem(id = "local", format = FormatType.EPUB), downloading = setOf(active.id))

        assertEquals(
            listOf(listOf(active.id), listOf(first.id, second.id), listOf(other.id)),
            store.entries.map(DownloadEntry::actionItemIds),
        )
        assertEquals(setOf(first.id, second.id, other.id), asked)
    }

    @Test
    fun `a newly queued book does not block the rest of its server`() = runBlocking {
        queue.enqueue(first, emptyList())
        keep(first, second)

        assertEquals(listOf(listOf(first.id), listOf(second.id)), store.entries.map(DownloadEntry::actionItemIds))
        assertEquals(setOf(second.id), asked)
    }

    @Test
    fun `a rejected server stays eligible on the next list change`() = runBlocking {
        reject = SourceType.KAVITA
        keep(first, other)
        assertEquals(setOf(other.id), asked)

        reject = null
        keep(first, other)
        assertEquals(setOf(first.id, other.id), asked)
        assertEquals(1, store.entries.count { it.sourceType == SourceType.GRIMMORY })
    }
}
