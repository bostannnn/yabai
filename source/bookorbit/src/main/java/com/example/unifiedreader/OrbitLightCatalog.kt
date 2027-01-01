package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.CatalogStatuses
import com.example.unifiedreader.data.bookorbit.setAsideStatus
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry

/** A partial answer is only evidence for upserts. Never use full-catalogue removal inference here. */
internal class OrbitLightCatalog(private val writer: RemoteCatalogWriter, val pages: OrbitLightPages) {
    private var stored: StoredRemoteCatalog? = null
    private var upserts = emptyList<BookOrbitCatalogEntry>()

    private suspend fun snapshot(): StoredRemoteCatalog = stored
        ?: checkNotNull(writer.getStoredSourceCatalog(orbitSource)).also { stored = it }

    private suspend fun items(ids: Set<String>): Map<String, ReadableItem> {
        if (ids.isEmpty()) return emptyMap()
        return snapshot().items.asSequence().filter { it.id in ids }.mapNotNull { it.toDomainOrNull() }.associateBy { it.id }
    }

    suspend fun prepare(
        api: BookOrbitApi, session: BookOrbitStoredSession,
    ): List<BookOrbitCatalogEntry> {
        val history = items(pages.historyOnly.mapTo(hashSetOf()) { it.localKey() }).values
            .filter { session.selected(it.libraryId) }.map { it.storedCard() }
        // A closing reader can save after the queue snapshot. Only full Sync can move its locator.
        val old = items(pages.changed.mapTo(hashSetOf()) { it.item.id })
        val changed = pages.changed.filterNot { card ->
            val previous = old[card.item.id]?.remoteFileId ?: session.cardRevisions[card.item.bookId]?.substringBefore(':')
            previous != null && previous != card.item.remoteFileId
        }
        val grouped = changed.filter { it.item.remoteSeries != null }
        val series = grouped.filterNot { it.item.sameSeriesPosition(old[it.item.id]) }
            .mapTo(hashSetOf()) { checkNotNull(it.item.remoteSeries).id }
        val cards = changed.map { card ->
            val item = card.item
            val previous = old[item.id]
            if (previous == null || item.remoteSeries == null || item.remoteSeries?.id in series) card else {
                card.copy(item = item.copy(remoteSeries = previous.remoteSeries, seriesCoverUrl = previous.seriesCoverUrl))
            }
        }
        upserts = if (series.isEmpty()) cards else refreshSeries(api, session, cards, series)
        return upserts.take(cards.size) + history
    }

    private suspend fun refreshSeries(
        api: BookOrbitApi, session: BookOrbitStoredSession, cards: List<BookOrbitCatalogEntry>, series: Set<Long>,
    ): List<BookOrbitCatalogEntry> {
        // Include stored siblings when deciding if ties need the server's own series order.
        val ids = cards.mapTo(hashSetOf()) { it.item.id }
        val siblings = snapshot().items.asSequence().filter { it.id !in ids }.mapNotNull { it.toDomainOrNull() }
            .filter { it.remoteSeries?.id in series }.map { it.storedCard() }
        val group = cards.filter { it.item.remoteSeries?.id in series } + siblings
        val enriched = api.withSeries(group, session.librarySync).associateBy { it.item.id }
        // Keep the changed books first. Reordered siblings are catalogue writes only.
        return cards.map { enriched[it.item.id] ?: it } + enriched.values.filter { it.item.id !in ids }
    }

    suspend fun save(session: BookOrbitStoredSession): RemoteCatalogSyncOutcome<Unit> {
        if (upserts.isEmpty()) return RemoteCatalogSyncOutcome(
            session.librarySync.ids.size, pages.marks.formats.values.sum(), pages.marks.formats,
            null, emptyList(), hasCatalogChanges = false,
        )
        val old = snapshot()
        val byId = old.byId
        val now = System.currentTimeMillis()
        val rows = upserts.map { card ->
            val previous = byId[card.item.id]
            val row = card.item.toCatalogRow(now)
            row.copy(description = row.description ?: previous?.description)
        }
        val delta = planRemoteCatalogRefresh(
            sourceType = orbitSource, libraries = null, items = rows, stored = old, statuses = upserts.orbitStatuses(),
        )
        if (delta != null) writer.applySourceCatalogDelta(delta)
        val result = byId + delta?.upsertItems.orEmpty().associateBy { it.id }
        val counts = result.values.groupingBy { FormatType.valueOf(it.format) }.eachCount()
        return RemoteCatalogSyncOutcome(old.libraries.size, result.size, counts, null, emptyList(), delta?.hasCatalogChanges == true)
    }
}

private fun ReadableItem.sameSeriesPosition(old: ReadableItem?) =
    old != null && libraryId == old.libraryId && remoteSeries?.id == old.remoteSeries?.id &&
        remoteSeries?.number == old.remoteSeries?.number

private fun ReadableItem.storedCard() = BookOrbitCatalogEntry(this, null, null, null, null)

// Stored siblings and cards without readStatus keep the value in Room. An explicit null clears it.
internal fun List<BookOrbitCatalogEntry>.orbitStatuses() = CatalogStatuses(
    asSequence().filter { it.hasReadStatus }.associate { it.item.id to it.readStatus.setAsideStatus() },
)
