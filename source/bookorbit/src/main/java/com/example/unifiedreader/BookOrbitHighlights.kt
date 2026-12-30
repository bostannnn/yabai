package com.example.unifiedreader

import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.annotations.AnnotationSync
import com.example.unifiedreader.feature.annotations.HighlightProjection
import com.example.unifiedreader.feature.annotations.highlightReceipt
import com.example.unifiedreader.feature.settings.UploadRecord
import com.example.unifiedreader.data.repository.JournalUploadLocks
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

@Singleton
class BookOrbitHighlights @Inject constructor(
    private val edits: BookOrbitListEdits,
    private val locks: JournalUploadLocks,
    @ApplicationScope private val scope: CoroutineScope,
) : AnnotationSync {
    private val sync = OrbitHighlightSync(edits.database, edits.queue)
    override val source = orbitSource
    override val owner get() = edits.queue.session?.listOwner
    override val owners = edits.queue.sessions.map { it?.listOwner }.distinctUntilChanged()

    override suspend fun refresh(item: ReadableItem): Map<String, HighlightProjection> {
        val expected = owner ?: return emptyMap()
        return withContext(Dispatchers.IO) {
            locks.withLock(orbitSource) {
                val session = edits.queue.session ?: return@withLock emptyMap()
                if (session.listOwner != expected) return@withLock emptyMap()
                val book = edits.selectedItems(session, listOf(item.id))[item.id] ?: item
                val opened = book.copy(remoteFileId = item.remoteFileId)
                if (opened.remoteId != null && opened.remoteFileId != null) sync.open(opened) else emptyMap()
            }
        }
    }

    override fun changed(itemId: String) = retry(owner, listOf(itemId))

    internal fun retry(expected: String?, ids: List<String>) {
        if (ids.isEmpty() || expected == null) return
        scope.launch(Dispatchers.IO) {
            // The Room row is the durable retry queue. A failed delivery stays visible in Settings.
            runSuspendCatching {
                locks.withLock(orbitSource) {
                    val session = edits.queue.session ?: return@withLock
                    if (session.listOwner == expected) sync.flush(edits.selectedItems(session, ids).values.toList())
                }
            }
        }
    }
}

@OptIn(ExperimentalCoroutinesApi::class)
internal fun BookOrbitListEdits.withHighlightUploads() = uploadSnapshot().flatMapLatest { (session, changes) ->
    if (session == null) flowOf(Triple(session, changes, emptyList<UploadRecord>()))
    else database.annotationDao().waiting(orbitSource.name, session.listOwner).map { marks ->
        Triple(session, changes, marks.map { UploadRecord(it.itemId, it, unavailable = it.highlightReceipt.unavailable) })
    }
}
