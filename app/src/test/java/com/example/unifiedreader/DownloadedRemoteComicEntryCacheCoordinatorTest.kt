package com.example.unifiedreader

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class DownloadedRemoteComicEntryCacheCoordinatorTest {
    @Test
    fun `empty cached entry list is refreshed from archive`() = runTest {
        val archiveEntryCache = DownloadedRemoteComicArchiveEntryCache()
        val coordinator = DownloadedRemoteComicEntryCacheCoordinator(archiveEntryCache)
        archiveEntryCache.put("comic-1", "book.cbz", emptyList())
        var loadCount = 0

        val result = coordinator.entryNamesFor("comic-1", { "book.cbz" }) {
            loadCount += 1
            listOf("recovered-page")
        }

        assertEquals(listOf("recovered-page"), result?.names)
        assertEquals(listOf("recovered-page"), archiveEntryCache.get("comic-1", "book.cbz"))
        assertEquals(1, loadCount)
    }

    @Test
    fun `a load cannot overwrite a replacement in the shared archive cache`() = runTest {
        val cache = DownloadedRemoteComicArchiveEntryCache()
        val coordinator = DownloadedRemoteComicEntryCacheCoordinator(cache)
        val replacement = DownloadedRemoteComicEntryCacheCoordinator(cache)

        val names = coordinator.entryNamesFor("comic", { "book.cbz" }) {
            replacement.invalidate("comic")
            replacement.entryNamesFor("comic", { "book.cbz" }) { listOf("new") }
            listOf("old")
        }

        assertEquals(listOf("new"), names?.names)
        assertEquals(listOf("new"), cache.get("comic", "book.cbz"))
    }

    @Test
    fun `invalidation resolves the replacement URI even when the original file still exists`() = runTest {
        val cache = DownloadedRemoteComicArchiveEntryCache()
        val coordinator = DownloadedRemoteComicEntryCacheCoordinator(cache)
        val archives = mapOf("old.cbz" to listOf("old.jpg"), "new.cbz" to listOf("new.jpg"))
        var current = "old.cbz"
        val loads = mutableListOf<String>()

        val names = coordinator.entryNamesFor("comic", { current }) { uri ->
            loads += uri
            if (loads.size == 1) {
                current = "new.cbz"
                coordinator.invalidate("comic")
            }
            archives.getValue(uri)
        }

        assertEquals(listOf("old.cbz", "new.cbz"), loads)
        assertEquals(listOf("new.jpg"), names?.names)
        assertNull(cache.get("comic", "old.cbz"))
        assertEquals(names?.names, cache.get("comic", "new.cbz"))
        current = "old.cbz"
        assertEquals(listOf("old.jpg"), coordinator.entryNamesFor("comic", { current }) { archives.getValue(it) }?.names)
    }

    @Test
    fun `stale in-flight entry load is discarded after invalidation`() = runTest {
        val archiveEntryCache = DownloadedRemoteComicArchiveEntryCache()
        val coordinator = DownloadedRemoteComicEntryCacheCoordinator(archiveEntryCache)
        val firstLoadStarted = CompletableDeferred<Unit>()
        val releaseFirstLoad = CompletableDeferred<Unit>()
        var loadCount = 0

        val result = backgroundScope.async {
            coordinator.entryNamesFor("comic-1", { "book.cbz" }) {
                loadCount += 1
                when (loadCount) {
                    1 -> {
                        firstLoadStarted.complete(Unit)
                        releaseFirstLoad.await()
                        listOf("stale-page")
                    }

                    else -> listOf("fresh-page")
                }
            }
        }

        firstLoadStarted.await()
        coordinator.invalidate("comic-1")
        releaseFirstLoad.complete(Unit)

        assertEquals(listOf("fresh-page"), result.await()?.names)
        assertEquals(listOf("fresh-page"), archiveEntryCache.get("comic-1", "book.cbz"))
        assertEquals(2, loadCount)
    }
}
