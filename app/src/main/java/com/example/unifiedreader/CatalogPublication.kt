package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.CatalogStatusSnapshot
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.repository.CatalogBooks
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow

/** One publication boundary for full reads, startup seeds and the independent sparse observer.
 * Room serializes the short status reads. Mapping and delivery may finish in a different order.
 */
internal class CatalogPublication {
    private val books = MutableStateFlow(CatalogBooks(emptyList()))
    val state = books.asStateFlow()
    private var revision = -1L
    private var latest = CatalogStatusSnapshot(-1L, -1L, emptyMap())
    private var generation = 0L

    @Synchronized
    fun ticket() = generation

    @Synchronized
    fun full(items: List<ReadableItem>, snapshot: CatalogStatusSnapshot): Boolean {
        if (snapshot.revision < latest.revision) return false
        // Advance even when StateFlow suppresses an equal final result.
        generation++
        revision = snapshot.revision
        if (snapshot.order >= latest.order) latest = snapshot
        books.value = CatalogBooks(items, latest.statuses)
        return true
    }

    // False requests a fresh pair. An outer rollback can advance the in-memory revision
    // without committing any structural invalidation for the observer to deliver.
    @Synchronized
    fun status(snapshot: CatalogStatusSnapshot): Boolean {
        if (snapshot.order <= latest.order || snapshot.revision < latest.revision) return true
        latest = snapshot
        val ready = canPublishStatus(snapshot)
        if (ready) books.value = books.value.copy(statuses = snapshot.statuses)
        return ready
    }

    private fun canPublishStatus(snapshot: CatalogStatusSnapshot): Boolean =
        revision < 0L || snapshot.revision == revision

    @Synchronized
    fun seed(ticket: Long, source: SourceType, items: List<ReadableItem>, snapshot: CatalogStatusSnapshot) {
        if (ticket != generation || snapshot.revision < revision) return
        val current = books.value.items
        if (current.isNotEmpty() && revision != snapshot.revision) return
        if (snapshot.order >= latest.order || current.none { it.sourceType == source }) {
            full(current.filterNot { it.sourceType == source } + items, snapshot)
        }
    }
}
