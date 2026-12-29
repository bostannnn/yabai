package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitHistoryItem
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.journal.JournalReadingEventType.STARTED
import com.example.unifiedreader.journal.JournalReadingEvent
import javax.inject.Inject
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope

private const val DETAIL_CONCURRENCY = 4

private data class History(
    val reads: Map<Long?, List<BookOrbitHistoryItem>>,
    val timeline: Map<Long?, List<BookOrbitSession>>?,
    val weekly: Set<Long>,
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
        sync: OrbitJournalSync,
    ): Boolean {
        val pending = sync.pending
        val failures = sync.failures
        // With no new/changed cards and no pending work, even history pagination is unnecessary.
        val candidates = cards.filter { card ->
            card.item.id in pending || session.cardRevisions[card.item.bookId] != card.revision()
        }
        if (candidates.isEmpty()) return true
        val before = rows.snapshot()
        val reads = api.allHistory()
        val timeline = api.timeline(session.info)
        val weekly = if (timeline == null && cards.isNotEmpty()) {
            val since = session.librarySync.lastSyncedAt?.takeIf { cards.all { it.item.bookId in session.cardRevisions } }
            api.weeklyBooks(reads.values, cards, since)
        } else emptySet()
        val history = History(reads, timeline, weekly)
        val next = mutableMapOf<String, OrbitJournal>()
        val changed = candidates.filter { card ->
            val book = card.item.bookId
            card.item.id in pending || book in session.cardRevisions || card.hasReadingState() ||
                book in reads || book in timeline.orEmpty() || book in weekly
        }
        for (batch in changed.chunked(DETAIL_CONCURRENCY)) {
            queue.checkCurrent(session)
            val group = coroutineScope {
                batch.map { card ->
                    async {
                        val item = card.item
                        val old = before[item.id] ?: OrbitJournal()
                        failures.attempt(item) {
                            val fresh = if (item.id in sync.edited) card.copy(personalRating = old.entry?.rating?.div(2.0)) else card
                            item.id to api.load(
                                fresh, old, history, progress,
                                UploadState(queue.session?.progressEchoes?.get(item.fileId), failures.failed(item)),
                            )
                        }
                    }
                }.awaitAll()
            }
            next.putAll(group.filterNotNull())
        }
        queue.checkCurrent(session)
        rows.replace(before, next)
        failures.problem()?.let { throw it }
        return next.values.all { it.attemptsComplete }
    }

    private class UploadState(val echo: Long?, val failed: Boolean)

    private suspend fun BookOrbitApi.load(
        card: BookOrbitCatalogEntry,
        previous: OrbitJournal,
        history: History,
        progress: ProgressSyncStore,
        upload: UploadState,
    ): OrbitJournal {
        val item = card.item
        val book = catalog.getBook(item.bookId)
        requireOrbit(book.id == item.bookId)
        val status = book.readStatus ?: card.readStatus
        val active = history.active(card, previous) ||
            status?.status?.let { it != BookOrbitStatus.UNREAD.value } == true
        val readingNow = status?.status == BookOrbitStatus.READING.value || status?.status == BookOrbitStatus.REREADING.value
        val precise = if (readingNow || card.progress != null || progress.getProgress(item) != null) {
            reading.getBookProgress(item.bookId).singleOrNull { it.fileId == item.fileId }
        } else null
        if (!upload.failed || progress.getProgress(item)?.syncState != SyncState.DIRTY) {
            progress.acceptOrbitPosition(item, rows.forReading(item.bookId, status), precise, card.progress?.percent, upload.echo)
        }
        val sessions = sessionsFor(item, active, history.timeline, previous)
        val sittings = item.orbitSessions(sessions, previous.sessions, upload.failed)
        val attempts = if (active || sittings.isNotEmpty()) attemptsFor(item.bookId) else OrbitAttempts(emptyList(), true)
        val events = item.orbitEvents(attempts.items, status, sittings, sessions).toMutableList()
        if (readingNow) previous.retainStart(events)
        return OrbitJournal(
            attemptsComplete = attempts.complete,
            events = previous.mergeEvents(events, attempts.complete),
            sessions = sittings,
            entry = previous.mergeEntry(item.orbitEntry(book, card.personalRating)),
        )
    }

    private fun OrbitJournal.retainStart(events: MutableList<JournalReadingEvent>) {
        // A position can start the book without BookOrbit supplying a start date.
        if (events.none { it.remoteEventId == "start" }) {
            this.events.maxByOrNull { it.occurredAtEpochMillis }?.takeIf {
                it.eventType == STARTED && it.syncState == SyncState.CLEAN &&
                    (it.remoteEventId == "status" || it.remoteEventId == "reread")
            }?.let(events::add)
        }
    }

    private suspend fun BookOrbitApi.sessionsFor(
        item: ReadableItem,
        active: Boolean,
        timeline: Map<Long?, List<BookOrbitSession>>?,
        previous: OrbitJournal,
    ): List<BookOrbitSession> {
        val listed = timeline?.get(item.bookId).orEmpty()
        // A missing session on a timeline can also mean the day was cut short. Verify
        // removals against the complete per-book list, including an empty last page.
        val seen = listed.mapTo(mutableSetOf()) { it.id }
        val missing = previous.sessions.mapNotNull { it.remoteSessionId }.any { it.toLongOrNull() !in seen }
        val needsList = timeline == null && active
        return if (needsList || missing) allSessions(item.bookId) else listed
    }

    private fun History.active(card: BookOrbitCatalogEntry, previous: OrbitJournal) =
        card.item.bookId in weekly || card.progress != null || card.lastReadAt != null ||
            reads[card.item.bookId].orEmpty().isNotEmpty() || previous.hasActivity()

    private fun OrbitJournal.hasActivity() = sessions.isNotEmpty() || events.isNotEmpty()
}
