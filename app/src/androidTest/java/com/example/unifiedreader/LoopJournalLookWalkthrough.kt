package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SourceType.BOOKORBIT
import com.example.unifiedreader.core.model.SourceType.GRIMMORY
import com.example.unifiedreader.core.model.SourceType.KAVITA
import com.example.unifiedreader.core.model.SourceType.LOCAL
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.feature.journal.JournalDisplay
import com.example.unifiedreader.feature.journal.JournalDisplayStore
import com.example.unifiedreader.feature.journal.JournalScreen
import com.example.unifiedreader.feature.journal.JournalSourceChoice
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalItemSummary
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalRepository
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.util.Calendar
import kotlinx.coroutines.flow.flowOf
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/**
 * Shows the Journal with three months of made-up reading and holds it, so a person (or adb) can look at the
 * Overview, Days and a book's reading log on an emulator with empty data. Not a test: it asserts nothing.
 * Opt in with `-e journalLook true`; `-e theme Paper` and `-e holdSeconds 600` choose the palette and the time.
 * Add `-e servers true` for live server tabs. The starting rail source defaults to `-e rail GRIMMORY`.
 */
class LoopJournalLookWalkthrough {
    @get:Rule val rule = createComposeRule()

    @Test
    fun hold() {
        val arguments = InstrumentationRegistry.getArguments()
        assumeTrue(arguments.getString("journalLook") == "true")
        val theme = ThemeMode.entries.firstOrNull { it.name == arguments.getString("theme") } ?: ThemeMode.Graphite
        val servers = arguments.getString("servers") == "true"
        val rail = SourceType.entries.firstOrNull { it.name == arguments.getString("rail") } ?: GRIMMORY
        val snapshot = lookSnapshot(servers)
        val display = if (servers) null else JournalDisplay(snapshot)
        rule.setContent {
            UnifiedReaderTheme(theme) {
                // The app's front sheet gives its content this colour.
                CompositionLocalProvider(LocalContentColor provides LocalLoopColors.current.onBackground) {
                    Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background).statusBarsPadding()) {
                        if (display == null) ServerJournal(snapshot, rail)
                        else JournalScreen(
                            display, listOf(LOCAL),
                            onDeleteItemJournal = {}, onSaveJournalEntry = { _, _, _ -> },
                        )
                    }
                }
            }
        }
        // The test's clock draws the frames: without stepping it, taps would change nothing on screen.
        val seconds = arguments.getString("holdSeconds")?.toLongOrNull() ?: DefaultHoldSeconds
        val until = System.currentTimeMillis() + seconds * 1_000L
        rule.mainClock.autoAdvance = false
        while (System.currentTimeMillis() < until) {
            rule.mainClock.advanceTimeBy(FrameMillis)
            Thread.sleep(FrameMillis)
        }
    }
}

private val LookSourceOrder = listOf(GRIMMORY, KAVITA, BOOKORBIT, LOCAL)

@Composable
private fun ServerJournal(snapshot: JournalSnapshot, rail: SourceType) {
    val scope = rememberCoroutineScope()
    val store = remember(snapshot, rail) {
        val repository = object : JournalRepository by FakeJournalRepository() {
            override fun observeWriteState() = flowOf(snapshot)
        }
        JournalDisplayStore(repository, flowOf(emptyList()), scope).apply {
            setRail(rail)
            // The harness has a fixed rail and never loads or writes preferences.
            choose(JournalSourceChoice(rail))
        }
    }
    JournalScreen(
        display = store.display.collectAsState().value,
        sourceOrder = LookSourceOrder,
        onSource = store::choose,
        onDeleteItemJournal = {},
        onSaveJournalEntry = { _, _, _ -> },
    )
}

private const val DefaultHoldSeconds = 300L
private const val FrameMillis = 32L
private const val Minute = 60_000L

private class LookBook(
    val id: String,
    val title: String,
    val comic: Boolean,
    val pages: Int,
    val rating: Int?,
    val sources: List<SourceType> = listOf(GRIMMORY),
)

/** The fixture's books carry the mockups' names; nothing here is a real library. */
private val LookBooks = listOf(
    LookBook("lantern-road", "The Lantern Road", comic = false, pages = 684, rating = null),
    LookBook("field-guide", "A Field Guide to Fog", comic = false, pages = 312, rating = null),
    LookBook("lantern-keepers", "The Lantern Keepers", comic = false, pages = 540, rating = 10, sources = listOf(GRIMMORY, BOOKORBIT)),
    LookBook("salt-orchard", "The Salt Orchard", comic = false, pages = 402, rating = 7),
    LookBook("star-courier-3", "Star Courier #3", comic = true, pages = 24, rating = 8, sources = listOf(KAVITA)),
    LookBook("moon", "How to Lose a Moon", comic = false, pages = 280, rating = null, sources = listOf(LOCAL)),
)

/** One session: days before today, the clock as 2310 for 23:10, minutes, and where it began and ended, in percent. */
private class LookVisit(val book: Int, daysAgo: Int, clock: Int, val minutes: Int, fromPercent: Double, toPercent: Double) {
    val start = lookTime(daysAgo, clock / 100, clock % 100)

    // The journal keeps a place as a share of 1.
    val from = fromPercent / 100.0
    val to = toPercent / 100.0
}

private fun lookRecentVisits(): List<LookVisit> = listOf(
    // The Lantern Road: begun two days ago, with a long Sunday; two sessions eight minutes apart make one sitting.
    LookVisit(0, 2, 1415, 160, 8.0, 24.0),
    LookVisit(0, 1, 2240, 38, 24.0, 27.0),
    LookVisit(0, 0, 820, 30, 27.0, 29.5),
    LookVisit(0, 0, 858, 15, 29.5, 31.0),
    LookVisit(0, 0, 1340, 41, 31.0, 34.0),
    // A Field Guide to Fog: opened briefly yesterday.
    LookVisit(1, 1, 1902, 1, 12.0, 12.0),
    LookVisit(1, 40, 2110, 35, 0.0, 12.0),
    // Star Courier #3: one sitting today, finished.
    LookVisit(4, 0, 1105, 18, 0.0, 100.0),
)

/** The Lantern Keepers: evenings over three weeks, finished sixteen days ago; then twelve days without reading. */
private fun lookKeepersVisits(): List<LookVisit> = buildList {
    var place = 0.0
    for (day in (37 downTo 16).filter { it % 5 != 0 }) {
        val minutes = if (day % 7 < 2) 95 else 25 + day % 4 * 12
        val next = (place + (100.0 - place) / (day - 15) + 0.4).coerceAtMost(100.0)
        add(LookVisit(2, day, if (day % 3 == 0) 2330 else 2110, minutes, place, if (day == 16) 100.0 else next))
        place = next
    }
}

/** The Salt Orchard: weekend afternoons and nights in the two months before, finished 45 days ago. */
private fun lookOrchardVisits(): List<LookVisit> = buildList {
    var place = 0.0
    for (day in (80 downTo 45).filter { it % 2 != 0 || it % 7 == 0 }) {
        val sunday = day % 7 == 0
        val next = (place + 100.0 / 22).coerceAtMost(100.0)
        add(LookVisit(3, day, if (sunday) 1505 else 2205, if (sunday) 140 else 20 + day % 5 * 9, place, if (day == 45) 100.0 else next))
        place = next
    }
}

private fun lookSnapshot(servers: Boolean): JournalSnapshot {
    val visits = lookRecentVisits() + lookKeepersVisits() + lookOrchardVisits()
    val summaries = LookBooks.flatMapIndexed { index, book ->
        val reading = visits.filter { it.book == index }
        val sources = if (servers) book.sources else listOf(LOCAL)
        sources.map { source -> lookSummary(book, source, reading) }
    }
    return JournalSnapshot(
        events = summaries.flatMap(JournalItemSummary::events),
        sessions = summaries.flatMap(JournalItemSummary::sessions),
        entries = summaries.mapNotNull(JournalItemSummary::entry),
        itemSummaries = summaries,
    )
}

private fun lookSummary(book: LookBook, source: SourceType, visits: List<LookVisit>): JournalItemSummary {
    val item = JournalItemRef(
        if (source == LOCAL) book.id else source.remoteItemId(book.id), source, "look", book.title, coverUrl = null,
        itemKind = if (book.comic) ReadableItemKind.COMIC else ReadableItemKind.BOOK,
        format = if (book.comic) FormatType.CBZ else FormatType.EPUB,
    )
    val media = if (book.comic) JournalMediaType.COMIC else JournalMediaType.BOOK
    val sessions = visits.mapIndexed { number, visit ->
        val start = visit.start
        JournalReadingSession(
            "${item.itemId}-s$number", item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind,
            item.format, media, start, start + visit.minutes * Minute, visit.minutes * Minute,
            visit.from, visit.to, lookPage(book, visit.from), lookPage(book, visit.to), book.pages,
        )
    }.sortedBy(JournalReadingSession::startedAtEpochMillis)
    fun event(type: JournalReadingEventType, at: Long, from: Double, to: Double) = JournalReadingEvent(
        "${item.itemId}-${type.name}-$at", item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind,
        item.format, type, from, to, lookPage(book, from), lookPage(book, to), book.pages, at,
    )
    val events = buildList {
        sessions.firstOrNull()?.let {
            add(event(JournalReadingEventType.STARTED, it.startedAtEpochMillis, 0.0, it.toPercent ?: 0.0))
        }
        sessions.drop(1).forEach { session ->
            val from = session.fromPercent ?: 0.0
            add(event(JournalReadingEventType.CONTINUED, session.endedAtEpochMillis, from, session.toPercent ?: from))
        }
        sessions.lastOrNull()?.takeIf { it.toPercent == 1.0 }?.let {
            add(event(JournalReadingEventType.FINISHED, it.endedAtEpochMillis, 0.0, 1.0))
        }
        // Marked as read on a server: a finish with no reading behind it.
        if (book.id == "moon") add(event(JournalReadingEventType.FINISHED, lookTime(50, 12, 0), 0.0, 1.0))
    }
    val entry = book.rating?.let { rating ->
        val at = events.last().occurredAtEpochMillis
        ItemJournalEntry(
            item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind, item.format,
            rating, "", at, at,
        )
    }
    return JournalItemSummary(item, events, sessions, entry = entry)
}

private fun lookPage(book: LookBook, percent: Double): Int = (book.pages * percent).toInt().coerceAtLeast(1)

private fun lookTime(daysAgo: Int, hour: Int, minute: Int): Long = Calendar.getInstance().apply {
    add(Calendar.DAY_OF_YEAR, -daysAgo)
    set(Calendar.HOUR_OF_DAY, hour)
    set(Calendar.MINUTE, minute)
    set(Calendar.SECOND, 0)
    set(Calendar.MILLISECOND, 0)
}.timeInMillis
