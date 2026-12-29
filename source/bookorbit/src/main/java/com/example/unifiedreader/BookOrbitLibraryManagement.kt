package com.example.unifiedreader

import android.content.Context
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.downloads.DownloadQueueStore
import com.example.unifiedreader.feature.downloads.DownloadWorkScheduler
import com.example.unifiedreader.feature.library.LibraryBrowsePreferencesStore
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import dagger.hilt.android.qualifiers.ApplicationContext
import javax.inject.Inject
import javax.inject.Provider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.withContext

private val source = SourceType.BOOKORBIT

class BookOrbitLibraryManagement internal constructor(
    private val store: BookOrbitCredentialStore,
    private val writer: RemoteCatalogWriter,
    private val connectivity: RemoteSourceConnectivityPolicy,
    private val read: suspend () -> Set<String>,
    private val write: suspend (Set<String>) -> Unit,
    private val clearFiles: suspend () -> Unit,
    private val reader: ReaderSessionStore? = null,
) : RemoteLibraryManagement {
    @Inject constructor(
        store: BookOrbitCredentialStore,
        writer: RemoteCatalogWriter,
        connectivity: RemoteSourceConnectivityPolicy,
        preferences: LibraryBrowsePreferencesStore,
        files: Provider<BookOrbitLocalFiles>,
        reader: ReaderSessionStore,
    ) : this(
        store, writer, connectivity,
        { preferences.syncLibraryIds(source) },
        { preferences.setSyncLibraryIds(source, it) },
        { files.get().clear() }, reader,
    )

    override suspend fun selection() = read()

    override suspend fun select(ids: Set<String>) {
        // Empty means unrestricted in the store. Never turn a cleared picker into a sync of everything.
        require(ids.isNotEmpty())
        write(ids)
    }

    override suspend fun removeServer() = withContext(Dispatchers.IO + NonCancellable) {
        val ids = writer.getItemsForSourceType(source).mapTo(mutableSetOf()) { it.id }
        clearFiles()
        reader?.progressStoreForPull().use { progress ->
            commitThenClearProgress(ids, progress) {
                writer.replaceSourceCatalog(source, emptyList(), emptyList())
            }
        }
        write(emptySet())
        store.clear()
        connectivity.clear(source)
    }
}

/** Include books from previously deselected libraries, which no longer have catalog rows. */
class BookOrbitLocalFiles @Inject constructor(
    @ApplicationContext private val context: Context,
    private val queue: DownloadQueueStore,
    private val scheduler: DownloadWorkScheduler,
) {
    internal suspend fun clear() {
        queue.getEntries().filter { it.sourceType == source }.forEach {
            scheduler.cancelEntry(it.id)
            queue.deleteEntry(it.id)
        }
        context.clearBookOrbitDocuments()
    }
}
