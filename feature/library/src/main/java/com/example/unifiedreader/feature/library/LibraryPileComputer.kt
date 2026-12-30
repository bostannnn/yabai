package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryView
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import kotlin.math.roundToLong
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Only a named library scopes the pile. Status and location can take over the heading without changing it. */
fun LibraryFilterState.pileScope(source: SourceType): LibraryView.Library? =
    LibraryFilterState(libraries = libraries).libraryView(source) as? LibraryView.Library

/** The shelves and the reading order come from the whole source. */
class LibraryPileInput(
    val entries: List<LibraryPileEntry>,
    val order: LibraryReadingOrderCard?,
    val scope: LibraryView.Library? = null,
)

/** One library route's latest history and ordering. A cancelled producer may still be finishing a pass. */
class LibraryPileComputer {
    private val lock = Mutex()
    private var sessions = emptyList<JournalReadingSession>()
    private var events = emptyList<JournalReadingEvent>()
    private var byBook = emptyMap<String, BookSessions>()
    private var eventTimes = emptyMap<String, Long>()
    private var lastRead = emptyMap<String, Long>()
    private var previous = emptyList<LibraryPileEntry>()
    private var sorted = emptyList<LibraryPileEntry>()

    suspend fun compute(
        input: LibraryPileInput,
        journal: JournalSnapshot,
        progress: Map<String, ItemProgressSummary> = emptyMap(),
        pages: Map<String, Int> = emptyMap(),
    ): LibraryPile = withContext(Dispatchers.Default) {
        lock.withLock {
            val ordered = ordered(input.entries, journal)
            // Each published pile keeps its own index, even while the next one is being prepared.
            val pace = byBook
            orderedLibraryPileOf(ordered, input.order, scope = input.scope) { entry ->
                val id = entry.item.id
                val shown = progress[id] ?: entry.progress
                LibraryPileBook(entry, shown, pages[id], shown?.let { pace[id]?.timeLeft(it.fraction) })
            }
        }
    }

    internal fun ordered(entries: List<LibraryPileEntry>, journal: JournalSnapshot): List<LibraryPileEntry> {
        val sessionsChanged = sessions != journal.sessions
        val eventsChanged = events != journal.events
        if (sessionsChanged) {
            byBook = buildMap<String, BookSessions> {
                for (session in journal.sessions) getOrPut(session.itemId) { BookSessions() }.add(session)
            }
        }
        if (eventsChanged) {
            eventTimes = buildMap {
                for (event in journal.events) {
                    put(event.itemId, maxOf(get(event.itemId) ?: 0L, event.occurredAtEpochMillis))
                }
            }
        }
        // An equal list may be a fresh database result. Compare against that instance next time.
        sessions = journal.sessions
        events = journal.events
        if (sessionsChanged || eventsChanged) {
            lastRead = buildMap {
                putAll(eventTimes)
                byBook.forEach { (id, history) -> put(id, maxOf(get(id) ?: 0L, history.lastRead)) }
            }
        }
        if (sessionsChanged || eventsChanged || previous != entries) {
            sorted = entries.inPileOrder(lastRead)
            previous = entries
        }
        return sorted
    }
}

/** The forward sessions and thresholds of JournalReadingPace, accumulated once, rounded only at the final fraction. */
private class BookSessions {
    var lastRead = 0L
        private set
    private var millis = 0L
    private var share = 0.0

    fun add(session: JournalReadingSession) {
        lastRead = maxOf(lastRead, session.endedAtEpochMillis)
        val from = session.fromPercent ?: return
        val to = session.toPercent ?: return
        if (session.durationMillis > 0L && to > from) {
            millis += session.durationMillis
            share += to - from
        }
    }

    fun timeLeft(fraction: Float): Long? {
        val left = 1.0 - fraction.coerceIn(0f, 1f)
        if (left <= 0.0 || millis < MinPaceMillis || share < MinPaceShare) return null
        return (millis * left / share).roundToLong()
    }
}

private const val MinPaceMillis = 5 * 60_000L
private const val MinPaceShare = 0.02
