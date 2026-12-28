package com.example.unifiedreader

import com.example.unifiedreader.DownloadedRemoteComicArchiveEntryCache.Entry
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

class DownloadedRemoteComicEntryCacheCoordinator(
    private val archiveEntryCache: DownloadedRemoteComicArchiveEntryCache,
) {
    private val entryLoadMutex = Mutex()

    internal suspend fun entryNamesFor(
        itemId: String,
        currentUri: suspend (retry: Boolean) -> String?,
        loadEntryNames: suspend (String) -> List<String>,
    ): Entry? {
        val initial = archiveEntryCache.currentEntry(itemId)
        val uri = currentUri(false) ?: return null
        return if (initial.uri == uri && initial.names.isNotEmpty() && archiveEntryCache.currentEntry(itemId) === initial) {
            initial
        } else {
            entryLoadMutex.withLock { loadCurrentEntryNames(itemId, initial, uri, currentUri, loadEntryNames) }
        }
    }

    fun invalidate(
        itemId: String,
    ) {
        archiveEntryCache.invalidate(itemId)
    }

    private suspend fun loadCurrentEntryNames(
        itemId: String,
        initial: Entry,
        initialUri: String,
        currentUri: suspend (retry: Boolean) -> String?,
        loadEntryNames: suspend (String) -> List<String>,
    ): Entry? {
        while (true) {
            // Capture the generation before resolving the file, including on every retry.
            val entry = archiveEntryCache.currentEntry(itemId)
            val uri = if (entry === initial) initialUri else currentUri(true) ?: return null
            val loaded = if (entry.uri == uri && entry.names.isNotEmpty()) entry else Entry(uri, loadEntryNames(uri))
            if (archiveEntryCache.publish(itemId, entry, loaded)) return loaded
        }
    }
}
