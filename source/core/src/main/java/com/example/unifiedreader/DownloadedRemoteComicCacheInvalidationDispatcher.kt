package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemSourceType
import java.util.concurrent.CopyOnWriteArrayList
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.filter
import kotlinx.coroutines.flow.map

@Singleton
class DownloadedRemoteComicCacheInvalidationDispatcher @Inject constructor() {
    private val sourceListeners = CopyOnWriteArrayList<(SourceType) -> Unit>()
    private data class Invalidation(val itemId: String? = null, val source: SourceType? = null)
    private val listeners = CopyOnWriteArrayList<(String) -> Unit>()
    private val invalidations = MutableSharedFlow<Invalidation>(extraBufferCapacity = 16)

    fun register(
        listener: (String) -> Unit,
    ) {
        listeners += listener
    }

    fun observeInvalidations(
        itemId: String,
    ): Flow<Unit> = invalidations.filter {
        it.itemId == itemId || (it.source != null && it.source == remoteItemSourceType(itemId))
    }.map { Unit }

    fun registerSource(listener: (SourceType) -> Unit) {
        sourceListeners += listener
    }

    fun invalidateSource(source: SourceType) {
        sourceListeners.forEach { it(source) }
        invalidations.tryEmit(Invalidation(source = source))
    }

    fun invalidate(
        itemId: String,
    ) {
        invalidations.tryEmit(Invalidation(itemId = itemId))
        listeners.forEach { listener -> listener(itemId) }
    }
}
