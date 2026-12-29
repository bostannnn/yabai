package com.example.unifiedreader

import android.content.Context
import android.net.Uri
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isBookReaderFormat
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.writeFileAtomically
import java.io.File
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/** A temporary whole book, independent of the permanent downloads queue. */
abstract class ServerDocumentReadCache<S : StoredSourceSession>(
    private val context: Context,
    private val source: SourceType,
    private val store: SourceSessionStore<S>,
    private val connectivity: RemoteSourceConnectivityPolicy,
) : SourceDocumentReadCache {
    private val readCacheMutex = Mutex()

    protected abstract suspend fun download(session: S, item: ReadableItem, temporaryFile: File)

    final override fun hasCachedDocument(item: ReadableItem): Boolean =
        supports(item) && fileFor(item).hasReadableContent()

    final override suspend fun documentUriForReading(item: ReadableItem): Uri? {
        if (!supports(item)) return null
        val session = store.activeSessionFor(item)
        val file = fileFor(item, session)
        if (!file.hasReadableContent()) {
            if (session != null && item.remoteId != null && connectivity.canAttemptReaderContent(source)) {
                fetch(item, session, file)
            }
        }
        return Uri.fromFile(file).takeIf { file == fileFor(item) && file.hasReadableContent() }
    }

    private suspend fun fetch(item: ReadableItem, session: S, file: File) {
        readCacheMutex.withLock {
            if (file != fileFor(item) || file.hasReadableContent()) return@withLock
            runSuspendCatching {
                writeFileAtomically(file, "reader cache") { download(session, item, it) }
            }.onFailure { connectivity.recordReaderContentFailure(source, it) }.getOrThrow()
            connectivity.recordReaderContentSuccess(source)
        }
    }

    private fun supports(item: ReadableItem) = item.sourceType == source && item.format.isBookReaderFormat()

    protected open fun cacheFileName(item: ReadableItem, extension: String) =
        item.remoteCacheFileName(extension, fileKey = item.remoteFileId)

    protected open fun documentPrefix(session: S?): String = ""

    private val directory get() = File(context.applicationContext.cacheDir, "${source.name.lowercase()}-reader-documents")

    protected suspend fun clearDocuments(session: S) = readCacheMutex.withLock {
        val prefix = documentPrefix(session)
        require(prefix.isNotEmpty())
        directory.listFiles()?.filter { it.name.startsWith(prefix) }?.forEach { it.delete() }
    }

    private fun fileFor(item: ReadableItem, session: S? = store.sessionFlow.value) =
        File(directory, documentPrefix(session) + cacheFileName(item, item.format.name.lowercase()))

    private fun File.hasReadableContent() = isFile && length() > 0L
}
