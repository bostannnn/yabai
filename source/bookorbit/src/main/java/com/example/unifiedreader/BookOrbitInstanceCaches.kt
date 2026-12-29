package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext

class BookOrbitInstanceCaches @Inject constructor(
    private val temporary: BookOrbitDocumentReadCache,
    private val pages: BookOrbitPageSource,
    private val archives: DownloadedRemoteComicCacheInvalidationDispatcher,
) {
    internal suspend fun discard(previous: BookOrbitStoredSession) = withContext(NonCancellable + Dispatchers.IO) {
        pages.clear()
        archives.invalidateSource(SourceType.BOOKORBIT)
        temporary.discard(previous)
    }
}
