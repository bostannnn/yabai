package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.model.AppReadableFormats
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.writeFileAtomically
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.feature.reader.core.DownloadDeniedException
import dagger.hilt.android.qualifiers.ApplicationContext
import java.io.File
import javax.inject.Inject
import javax.inject.Singleton

private suspend fun BookOrbitServer.downloadFile(session: BookOrbitStoredSession, item: ReadableItem, destination: File) {
    if (!session.canDownload) throw DownloadDeniedException(DOWNLOAD_PERMISSION)
    val fileId = checkNotNull(item.remoteFileId?.toLongOrNull()) { "Sync BookOrbit to find this file." }
    try {
        withSession(session) { api -> api.media.download(fileId, destination) }
    } catch (failure: BookOrbitApiException) {
        throw if (failure.missingPermission) {
            DownloadDeniedException("BookOrbit refused this download. Check the key and its access to this library.")
        } else failure
    }
}

private fun BookOrbitStoredSession?.documentPrefix() = (this?.pageCacheIdentity ?: "offline") + "-"

@Singleton
class BookOrbitDocumentReadCache @Inject constructor(
    @ApplicationContext context: Context,
    store: BookOrbitCredentialStore,
    connectivity: RemoteSourceConnectivityPolicy,
    private val server: BookOrbitServer,
) : ServerDocumentReadCache<BookOrbitStoredSession>(context, SourceType.BOOKORBIT, store, connectivity) {
    override fun documentPrefix(session: BookOrbitStoredSession?) = session.documentPrefix()
    internal suspend fun discard(session: BookOrbitStoredSession) = clearDocuments(session)

    override fun cacheFileName(item: ReadableItem, extension: String) = item.remoteDocumentCacheFileName(extension)

    override suspend fun download(session: BookOrbitStoredSession, item: ReadableItem, temporaryFile: File) =
        server.downloadFile(session, item, temporaryFile)
}

@Singleton
class BookOrbitContentRepository @Inject constructor(
    @ApplicationContext context: Context,
    store: BookOrbitCredentialStore,
    private val server: BookOrbitServer,
    private val invalidation: DownloadedRemoteComicCacheInvalidationDispatcher = DownloadedRemoteComicCacheInvalidationDispatcher(),
) : RemoteDocumentDownloadRepository<BookOrbitStoredSession>(
    context, SourceType.BOOKORBIT, "bookorbit-documents", AppReadableFormats, store,
    "Connect to BookOrbit before opening books.",
) {
    override fun documentPrefix(session: BookOrbitStoredSession?) = session.documentPrefix()
    override fun onStoredDocumentChanged(item: ReadableItem) = invalidation.invalidate(item.id)

    override suspend fun download(session: BookOrbitStoredSession, item: ReadableItem, remoteItemId: String, destination: File) =
        writeFileAtomically(destination, "BookOrbit download") { server.downloadFile(session, item, it) }
}

class BookOrbitBookDescriptionSource @Inject constructor(
    private val store: BookOrbitCredentialStore,
    private val server: BookOrbitServer,
    private val rows: BookOrbitJournalStore? = null,
) : RemoteBookDescriptionSource {
    override suspend fun fetch(item: ReadableItem): FetchedDescription? {
        val session = store.activeSessionFor(item)
        val bookId = item.remoteId?.toLongOrNull()
        if (session == null || bookId == null || item.isSeriesContainer()) return null
        return runSuspendCatching {
            val old = rows?.entry(item.id)
            server.withSession(session) { api ->
                val detail = api.catalog.getBook(bookId)
                requireOrbit(detail.id == bookId)
                if (store.sessionFlow.value?.sameAccountAndServer(session) == true) {
                    rows?.acceptDetail(item.id, old, item.orbitEntry(detail, old?.rating?.div(2.0)))
                }
                FetchedDescription(detail.description)
            }
        }.getOrNull()
    }
}
