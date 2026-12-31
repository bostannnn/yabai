package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryView
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.journal.ReadingPaceAccumulator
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
            val history = byBook
            orderedLibraryPileOf(ordered, input.order, scope = input.scope) { entry ->
                val id = entry.item.id
                val shown = progress[id] ?: entry.progress
                LibraryPileBook(entry, shown, pages[id], shown?.let { history[id]?.pace?.timeLeftMillis(it.fraction) })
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

/** All sessions affect pile order, even those that contribute nothing to pace. */
private class BookSessions {
    var lastRead = 0L
        private set
    val pace = ReadingPaceAccumulator()

    fun add(session: JournalReadingSession) {
        lastRead = maxOf(lastRead, session.endedAtEpochMillis)
        pace.add(session)
    }
}
