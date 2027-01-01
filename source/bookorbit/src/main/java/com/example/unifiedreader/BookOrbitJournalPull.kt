package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.statusFor
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.isComicReaderFormat
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.data.bookorbit.setAsideStatus
import com.example.unifiedreader.journal.JournalReadingEventType.STARTED
import com.example.unifiedreader.journal.JournalReadingEvent
import javax.inject.Inject
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope

private const val DETAIL_CONCURRENCY = 4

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
        if (cards.isEmpty()) return true
        val before = rows.snapshot()
        val history = api.scopedHistory(session, cards, pending)
        val next = mutableMapOf<String, OrbitJournal>()
        val changed = cards.filter { it.item.id in before || history.includes(it) }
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

    internal suspend fun loadChanged(
        api: BookOrbitApi, history: BookOrbitScopedHistory, card: BookOrbitCatalogEntry,
        previous: OrbitJournal, progress: ProgressSyncStore,
    ): OrbitJournal = api.load(card, previous, history, progress, UploadState(null, false)).also {
        requireOrbit(it.attemptsComplete)
    }

    private fun BookOrbitScopedHistory.includes(card: BookOrbitCatalogEntry): Boolean {
        val book = card.item.bookId
        val listed = book in reads || book in timeline || book in weekly
        return listed || card.item.id in pending || card.hasReadingState()
    }

    private class UploadState(val echo: Long?, val failed: Boolean)

    private suspend fun BookOrbitApi.load(
        card: BookOrbitCatalogEntry,
        previous: OrbitJournal,
        history: BookOrbitScopedHistory,
        progress: ProgressSyncStore,
        upload: UploadState,
    ): OrbitJournal {
        val before = rows.database.readingStatusDao().statusFor(card.item.id)
        val book = catalog.getBook(card.item.bookId)
        requireOrbit(book.id == card.item.bookId)
        val status = if (book.hasReadStatus) book.readStatus else card.readStatus
        rows.observeReadingStatus(card.item, book, before)
        val active = history.active(card, previous) ||
            status?.status?.let { it != BookOrbitStatus.UNREAD.value } == true
        val sessions = sessionsFor(card.item, active, history, previous)
        val archive = rows.forHistory(history, card.item, sessions, media, active)
        val item = archive.item
        val readingNow = status?.status == BookOrbitStatus.READING.value || status?.status == BookOrbitStatus.REREADING.value
        val precise = if (history.needsPosition(card, readingNow, progress)) {
            reading.getBookProgress(item.bookId).singleOrNull { it.fileId == item.fileId }
        } else null
        if (!upload.failed || progress.getProgress(item)?.syncState != SyncState.DIRTY) {
            val observed = rows.forReading(item.bookId, status, resolve = !history.perBook)
            progress.acceptOrbitPosition(item, observed, precise, card.progress?.percent, upload.echo)
        }
        val sittings = item.orbitSessions(sessions, previous.sessions, archive.counts)
        val needsOpen = readingNow || previous.pending || status?.status == BookOrbitStatus.ON_HOLD.value
        val attempts = attemptsForPull(item, history, needsOpen, active || sittings.isNotEmpty())
        val events = item.orbitEvents(attempts.items, status, sittings, sessions).map(archive::resolve).toMutableList()
        if (readingNow || status.setAsideStatus() != null) previous.retainStart(events)
        return OrbitJournal(
            attemptsComplete = attempts.complete,
            archiveBindings = archive.bindings(history.owner, events),
            events = previous.mergeEvents(events, attempts.complete),
            sessions = sittings,
            entry = previous.mergeEntry(item.orbitEntry(book, card.personalRating)),
        )
    }

    private fun BookOrbitScopedHistory.needsPosition(card: BookOrbitCatalogEntry, reading: Boolean, store: ProgressSyncStore) =
        perBook || reading || card.showsProgress() || store.getProgress(card.item) != null

    private suspend fun BookOrbitApi.attemptsForPull(
        item: ReadableItem, history: BookOrbitScopedHistory, needsOpen: Boolean, active: Boolean,
    ): OrbitAttempts {
        val closed = history.reads[item.bookId].orEmpty()
        return when {
            !needsOpen && item.id !in history.pending && closed.isNotEmpty() -> closed.closedAttempts()
            history.perBook || active -> attemptsFor(item.bookId)
            else -> OrbitAttempts(emptyList(), true)
        }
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
        history: BookOrbitScopedHistory,
        previous: OrbitJournal,
    ): List<BookOrbitSession> {
        val listed = history.timeline[item.bookId].orEmpty()
        // A missing session on a timeline can also mean the day was cut short. Verify
        // removals against the complete per-book list, including an empty last page.
        val seen = listed.mapTo(mutableSetOf()) { it.id }
        val missing = previous.sessions.mapNotNull { it.remoteSessionId }.any { it.toLongOrNull() !in seen }
        val ambiguous = listed.any { it.bookFileId == null && it.fileFormat(item).isComicReaderFormat() }
        val needsList = history.perBook || ambiguous || (item.libraryId in history.fallback && active)
        return if (needsList || missing) allSessions(item.bookId) else listed
    }

    private fun BookOrbitScopedHistory.active(card: BookOrbitCatalogEntry, previous: OrbitJournal): Boolean {
        val listed = card.item.bookId in weekly || card.item.bookId in reads
        val recent = card.showsProgress() || card.lastReadAt != null
        return listed || recent || previous.hasActivity()
    }

    private fun OrbitJournal.hasActivity() = sessions.isNotEmpty() || events.isNotEmpty()
}
