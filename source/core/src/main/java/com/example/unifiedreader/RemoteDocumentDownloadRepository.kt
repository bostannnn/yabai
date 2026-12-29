package com.example.unifiedreader

import android.content.Context
import android.net.Uri
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isStreamOnly
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadResult
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

abstract class RemoteDocumentDownloadRepository<Session : StoredSourceSession>(
    private val context: Context,
    final override val sourceType: SourceType,
    private val storageDirectoryName: String,
    private val supportedFormats: Set<FormatType>,
    private val sessionStore: SourceSessionStore<Session>,
    private val missingSessionMessage: String,
) : RemoteItemDownloadDataSource {
    private val downloadLocks = FileDownloadLocks()

    // The queue's files go one at a time per server: each queue entry is its own worker, and transfers that
    // share the link run into the server's time limit per file. Opening a book does not wait here.
    private val queueLock = Mutex()
    internal open val documentFiles = RemoteDocumentFiles()
    private val paths = DocumentPaths()
    internal val downloadDirectory: File get() = paths.directory

    final override fun supports(
        item: ReadableItem,
    ): Boolean = item.sourceType == sourceType && item.format in supportedFormats && !item.isStreamOnly()

    final override fun storedDocumentUri(
        item: ReadableItem,
    ): Uri? {
        if (!supports(item)) return null
        val file = paths.fileFor(item)
        return if (documentFiles.isStoredDocument(file)) {
            Uri.fromFile(file)
        } else {
            null
        }
    }

    final override suspend fun downloadToLocalStorage(
        item: ReadableItem,
    ): Uri? = storedDocumentUri(item) ?: queueLock.withLock { prepareDocumentForReading(item)?.uri }

    final override suspend fun prepareDocumentForReading(
        item: ReadableItem,
    ): RemoteItemDownloadResult? {
        if (!supports(item)) return null
        storedDocumentUri(item)?.let { uri ->
            return RemoteItemDownloadResult(
                uri = uri,
                downloadedFromNetwork = false,
            )
        }
        val file = paths.fileFor(item)
        var downloadedFromNetwork = false
        downloadLocks.withLock(file) {
            storedDocumentUri(item)?.let { return@withLock }
            val session = sessionStore.activeSessionFor(item) ?: error(missingSessionMessage)
            if (file != paths.fileFor(item, session)) return@withLock
            val remoteItemId = item.remoteId ?: error("Unable to resolve ${sourceType.displayName()} item id.")
            download(
                session = session,
                item = item,
                remoteItemId = remoteItemId,
                destination = file,
            )
            onStoredDocumentChanged(item)
            downloadedFromNetwork = true
        }
        if (file != paths.fileFor(item)) return null
        return storedDocumentUri(item)?.let { uri ->
            RemoteItemDownloadResult(
                uri = uri,
                downloadedFromNetwork = downloadedFromNetwork,
            )
        }
    }

    final override suspend fun storedDocumentItemIds(
        items: List<ReadableItem>,
    ): Set<String> = withContext(Dispatchers.IO) {
        val session = sessionStore.sessionFlow.value
        val directory = downloadDirectory
        val names = documentFiles.listDocumentNames(directory)?.toHashSet()
        if (names == null) {
            // An unlistable directory can still allow lookup of a known name.
            if (!directory.isDirectory) return@withContext emptySet()
            return@withContext items.filter { storedDocumentUri(it) != null }.mapTo(mutableSetOf(), ReadableItem::id)
        }
        if (names.isEmpty()) return@withContext emptySet()
        buildSet {
            for (item in items) {
                if (!supports(item)) continue
                val name = paths.fileFor(item, session).name
                if (name in names && documentFiles.isStoredDocument(File(directory, name))) add(item.id)
            }
        }.takeIf { documentPrefix(session) == documentPrefix(sessionStore.sessionFlow.value) }.orEmpty()
    }

    final override suspend fun deleteStoredDocument(
        item: ReadableItem,
    ): Boolean = withContext(Dispatchers.IO) {
        if (!supports(item)) return@withContext false
        val file = paths.fileFor(item)
        val deleted = file.exists() && file.delete()
        if (deleted) {
            onStoredDocumentChanged(item)
        }
        deleted
    }

    protected abstract suspend fun download(
        session: Session,
        item: ReadableItem,
        remoteItemId: String,
        destination: File,
    )

    protected open fun onStoredDocumentChanged(
        item: ReadableItem,
    ) = Unit

    protected open fun cacheFileName(
        item: ReadableItem,
        extension: String,
    ): String = item.remoteDocumentCacheFileName(extension)

    protected open fun documentPrefix(session: Session?): String = ""

    private inner class DocumentPaths {
        val directory: File get() = File(context.applicationContext.filesDir, storageDirectoryName)

        fun fileFor(item: ReadableItem, session: Session? = sessionStore.sessionFlow.value): File =
            File(directory, documentPrefix(session) + cacheFileName(item, item.format.name.lowercase()))
    }
}

internal open class RemoteDocumentFiles {
    open fun listDocumentNames(directory: File): Array<String>? = directory.list()

    open fun isStoredDocument(file: File): Boolean = file.isFile && file.length() > 0L
}

fun ReadableItem.remoteDocumentCacheFileName(
    extension: String,
): String = listOfNotNull(
    id.toSafeFileSegment(),
    remoteFileId?.toSafeFileSegment(),
).joinToString(separator = "-").plus(".$extension")

private fun SourceType.displayName(): String = name.lowercase()
