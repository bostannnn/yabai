package com.example.unifiedreader

import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlinx.coroutines.flow.first

internal class OrbitLightReading(
    private val reader: ReaderSessionStore,
    private val rows: BookOrbitJournalStore,
    private val pull: BookOrbitJournalPull,
    private val queue: BookOrbitQueue,
) {
    // Includes failed and unlinked journal rows, resets, rereads and tombstoned highlights.
    // Read the queues without claiming, migrating or acknowledging any of their contents.
    suspend fun pending(session: BookOrbitStoredSession): Set<String> {
        reader.isHydratedFlow.first { it }
        return reader.pendingIds(rows) + pendingEdits(session)
    }

    private suspend fun pendingEdits(session: BookOrbitStoredSession): Set<String> {
        val pending = mutableSetOf<String>()
        val owner = session.listOwner
        rows.database.annotationDao().waiting(orbitSource.name, owner).first().mapTo(pending) { it.itemId }
        BookOrbitListEdits(rows.database, queue).pending(session).mapTo(pending) { it.itemId }
        pending.addAll(rows.database.listPreferenceDao().pendingTransitions(session))
        return pending
    }

    suspend fun reconcile(
        api: BookOrbitApi, session: BookOrbitStoredSession, cards: List<BookOrbitCatalogEntry>,
        finished: MutableSet<Long>,
    ) {
        val history = session.changedBookHistory()
        val before = rows.snapshot()
        for (card in cards) {
            queue.checkCurrent(session)
            if (queue.session?.queueHeld != false) return
            val item = card.item
            val old = before[item.id] ?: OrbitJournal()
            if (old.pending || old.unlinked || reader.getProgress(item)?.syncState?.waitingForOrbit == true) continue
            OrbitLightPosition(reader, rows, item).use { position ->
                val next = pull.loadChanged(api, history, card, old, position.progress)
                queue.checkCurrent(session)
                if (queue.session?.queueHeld != false) return
                // Journal and position writes compare their own snapshots. A list, highlight
                // or reread edit can arrive independently while these requests are in flight.
                if (item.id in pendingEdits(session) || item.id in rows.rereads()) return@use
                if (rows.replaceChanged(item.id, old, next) && position.commit()) finished.add(item.bookId)
            }
        }
    }
}
