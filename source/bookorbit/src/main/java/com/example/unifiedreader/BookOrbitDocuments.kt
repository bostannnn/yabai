package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.model.BookReaderFormats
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

private const val BOOKORBIT_DOCUMENTS = "bookorbit-documents"

/** Both caches can hold files from a library that is no longer selected. Called on IO. */
internal fun Context.clearBookOrbitDocuments() {
    check(File(filesDir, BOOKORBIT_DOCUMENTS).deleteRecursively())
    check(File(cacheDir, "${SourceType.BOOKORBIT.name.lowercase()}-reader-documents").deleteRecursively())
}

private suspend fun BookOrbitServer.downloadFile(session: BookOrbitStoredSession, item: ReadableItem, destination: File) {
    if (!session.canDownload) throw DownloadDeniedException(DOWNLOAD_PERMISSION)
    val fileId = checkNotNull(item.remoteFileId?.toLongOrNull()) { "Sync BookOrbit to find this file." }
    try {
        withSession(session) { api -> api.media.download(fileId, destination) }
    } catch (failure: BookOrbitApiException) {
        throw if (failure.missingPermission) DownloadDeniedException(DOWNLOAD_PERMISSION) else failure
    }
}

@Singleton
class BookOrbitDocumentReadCache @Inject constructor(
    @ApplicationContext context: Context,
    store: BookOrbitCredentialStore,
    connectivity: RemoteSourceConnectivityPolicy,
    private val server: BookOrbitServer,
) : ServerDocumentReadCache<BookOrbitStoredSession>(context, SourceType.BOOKORBIT, store, connectivity) {
    override suspend fun download(session: BookOrbitStoredSession, item: ReadableItem, temporaryFile: File) =
        server.downloadFile(session, item, temporaryFile)
}

@Singleton
class BookOrbitContentRepository @Inject constructor(
    @ApplicationContext context: Context,
    store: BookOrbitCredentialStore,
    private val server: BookOrbitServer,
) : RemoteDocumentDownloadRepository<BookOrbitStoredSession>(
    context, SourceType.BOOKORBIT, BOOKORBIT_DOCUMENTS, BookReaderFormats, store,
    "Connect to BookOrbit before opening books.",
) {
    override suspend fun download(session: BookOrbitStoredSession, item: ReadableItem, remoteItemId: String, destination: File) =
        writeFileAtomically(destination, "BookOrbit download") { server.downloadFile(session, item, it) }

    override fun cacheFileName(item: ReadableItem, extension: String) =
        item.remoteCacheFileName(extension, fileKey = item.remoteFileId)
}

class BookOrbitBookDescriptionSource @Inject constructor(
    private val store: BookOrbitCredentialStore,
    private val server: BookOrbitServer,
) : RemoteBookDescriptionSource {
    override suspend fun fetch(item: ReadableItem): FetchedDescription? {
        val session = store.activeSessionFor(item)
        val bookId = item.remoteId?.toLongOrNull()
        if (session == null || bookId == null) return null
        return runSuspendCatching {
            server.withSession(session) { api -> FetchedDescription(api.catalog.getBook(bookId).description) }
        }.getOrNull()
    }
}
