package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitHistoryItem
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import javax.inject.Inject
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope

private const val DETAIL_CONCURRENCY = 4

private data class History(
    val reads: Map<Long?, List<BookOrbitHistoryItem>>,
    val timeline: Map<Long?, List<BookOrbitSession>>?,
)

class BookOrbitJournalPull @Inject constructor(
    private val queue: BookOrbitQueue,
    private val rows: BookOrbitJournalStore,
) {
    internal suspend fun pull(
        api: BookOrbitApi,
        session: BookOrbitStoredSession,
        cards: List<BookOrbitCatalogEntry>,
        progress: ProgressSyncStore,
    ) {
        val before = rows.snapshot()
        val history = History(api.allHistory(), api.timeline(session.info))
        val next = mutableMapOf<String, OrbitJournal>()
        // The query fixture omits personalNote entirely, even for an unread book. Only
        // details can distinguish a new note, an unchanged one and a deletion.
        for (batch in cards.chunked(DETAIL_CONCURRENCY)) {
            queue.checkCurrent(session)
            val group = coroutineScope {
                batch.map { card ->
                    async {
                        val item = card.item
                        val old = before[item.id] ?: OrbitJournal()
                        item.id to queue.forBook(item) { api.load(card, old, history, progress) }
                    }
                }.awaitAll()
            }
            next.putAll(group)
        }
        queue.checkCurrent(session)
        rows.replace(before, next)
    }

    private suspend fun BookOrbitApi.load(
        card: BookOrbitCatalogEntry,
        previous: OrbitJournal,
        history: History,
        progress: ProgressSyncStore,
    ): OrbitJournal {
        val item = card.item
        val book = catalog.getBook(item.bookId)
        requireOrbit(book.id == item.bookId)
        val status = book.readStatus ?: card.readStatus
        val reads = history.reads[item.bookId].orEmpty()
        val active = card.progress != null || reads.isNotEmpty() || previous.hasActivity() ||
            status?.status?.let { it != BookOrbitStatus.UNREAD.value } == true
        val readingNow = status?.status == BookOrbitStatus.READING.value || status?.status == BookOrbitStatus.REREADING.value
        val precise = if (readingNow || card.progress != null || progress.getProgress(item) != null) {
            reading.getBookProgress(item.bookId).singleOrNull { it.fileId == item.fileId }
        } else null
        progress.acceptOrbitPosition(item, status, precise, card.progress?.percent)
        val sessions = sessionsFor(item, active, history.timeline, previous)
        val sittings = item.orbitSessions(sessions, previous.sessions)
        val attempts = if (active || sittings.isNotEmpty()) attemptsFor(item, reads) else emptyList()
        return OrbitJournal(
            events = item.orbitEvents(attempts, status, sittings),
            sessions = sittings,
            entry = item.orbitEntry(book, card.personalRating),
        )
    }

    private suspend fun BookOrbitApi.sessionsFor(
        item: ReadableItem,
        active: Boolean,
        timeline: Map<Long?, List<BookOrbitSession>>?,
        previous: OrbitJournal,
    ): List<BookOrbitSession> {
        val listed = timeline?.get(item.bookId).orEmpty()
        val ambiguous = listed.any { it.format != null && !it.format.equals(item.remoteFileType, ignoreCase = true) }
        // A missing session on a timeline can also mean the day was cut short. Verify
        // removals against the complete per-book list, including an empty last page.
        val seen = listed.mapTo(mutableSetOf()) { it.id }
        val missing = previous.sessions.mapNotNull { it.remoteSessionId }.any { it.toLongOrNull() !in seen }
        val needsList = timeline == null && active
        return if (needsList || ambiguous || missing) allSessions(item.bookId) else listed
    }

    private fun OrbitJournal.hasActivity() = sessions.isNotEmpty() || events.isNotEmpty()

    private suspend fun BookOrbitApi.attemptsFor(item: ReadableItem, reads: List<BookOrbitHistoryItem>) =
        sessions.getAttempts(item.bookId).let { page ->
            // The attempt route has no paging arguments. History covers older completed reads.
            val combined = (page.items + reads.map { it.asAttempt() }).distinctBy { it.id }
            requireOrbit(combined.size >= page.total)
            combined
        }
}
