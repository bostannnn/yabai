package com.example.unifiedreader

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.journal.JournalScreen
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalItemSummary
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.util.Calendar
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/**
 * Shows the Journal with three months of made-up reading and holds it, so a person (or adb) can look at the
 * Overview, Days and a book's reading log on an emulator with empty data. Not a test: it asserts nothing.
 * Opt in with `-e journalLook true`; `-e theme Paper` and `-e holdSeconds 600` choose the palette and the time.
 */
class LoopJournalLookWalkthrough {
    @get:Rule val rule = createComposeRule()

    @Test
    fun hold() {
        val arguments = InstrumentationRegistry.getArguments()
        assumeTrue(arguments.getString("journalLook") == "true")
        val theme = ThemeMode.entries.firstOrNull { it.name == arguments.getString("theme") } ?: ThemeMode.Graphite
        val snapshot = lookSnapshot()
        rule.setContent {
            UnifiedReaderTheme(theme) {
                Box(Modifier.fillMaxSize().background(LocalLoopColors.current.background).statusBarsPadding()) {
                    JournalScreen(snapshot, listOf(SourceType.LOCAL), onDeleteItemJournal = {}, onSaveJournalEntry = { _, _, _ -> })
                }
            }
        }
        Thread.sleep((arguments.getString("holdSeconds")?.toLongOrNull() ?: DefaultHoldSeconds) * 1_000L)
    }
}

private const val DefaultHoldSeconds = 300L
private const val Minute = 60_000L

private class LookBook(val id: String, val title: String, val comic: Boolean, val pages: Int, val rating: Int?)

/** The fixture's books carry the mockups' names; nothing here is a real library. */
private val LookBooks = listOf(
    LookBook("lantern-road", "The Lantern Road", comic = false, pages = 684, rating = null),
    LookBook("field-guide", "A Field Guide to Fog", comic = false, pages = 312, rating = null),
    LookBook("lantern-keepers", "The Lantern Keepers", comic = false, pages = 540, rating = 10),
    LookBook("salt-orchard", "The Salt Orchard", comic = false, pages = 402, rating = 7),
    LookBook("star-courier-3", "Star Courier #3", comic = true, pages = 24, rating = 8),
    LookBook("moon", "How to Lose a Moon", comic = false, pages = 280, rating = null),
)

/** One sitting or part of one: days before today, the clock, minutes, and where it began and ended in the book. */
private class LookVisit(val book: Int, val daysAgo: Int, val hour: Int, val minute: Int, val minutes: Int, val from: Double, val to: Double)

private fun lookVisits(): List<LookVisit> = buildList {
    // The Lantern Road: begun two days ago, with a long Sunday; two sessions eight minutes apart make one sitting.
    add(LookVisit(0, 2, 14, 15, 160, 8.0, 24.0))
    add(LookVisit(0, 1, 22, 40, 38, 24.0, 27.0))
    add(LookVisit(0, 0, 8, 20, 30, 27.0, 29.5))
    add(LookVisit(0, 0, 8, 58, 15, 29.5, 31.0))
    add(LookVisit(0, 0, 13, 40, 41, 31.0, 34.0))
    // A Field Guide to Fog: opened briefly yesterday.
    add(LookVisit(1, 1, 19, 2, 1, 12.0, 12.0))
    add(LookVisit(1, 40, 21, 10, 35, 0.0, 12.0))
    // Star Courier #3: one sitting today, finished.
    add(LookVisit(4, 0, 11, 5, 18, 0.0, 100.0))
    // The Lantern Keepers: evenings over three weeks, finished sixteen days ago; then twelve days without reading.
    var place = 0.0
    for (day in 37 downTo 16) {
        if (day % 5 == 0) continue
        val late = day % 3 == 0
        val minutes = if (day % 7 < 2) 95 else 25 + day % 4 * 12
        val step = (100.0 - place) / ((day - 15).coerceAtLeast(1)) + 0.4
        val next = (place + step).coerceAtMost(100.0)
        add(LookVisit(2, day, if (late) 23 else 21, if (late) 30 else 10, minutes, place, if (day == 16) 100.0 else next))
        place = next
    }
    // The Salt Orchard: weekend afternoons and nights in the two months before, finished 45 days ago.
    place = 0.0
    for (day in 80 downTo 45) {
        if (day % 2 == 0 && day % 7 != 0) continue
        val minutes = if (day % 7 == 0) 140 else 20 + day % 5 * 9
        val next = (place + 100.0 / 22).coerceAtMost(100.0)
        add(LookVisit(3, day, if (day % 7 == 0) 15 else 22, 5, minutes, place, if (day == 45) 100.0 else next))
        place = next
    }
}

private fun lookSnapshot(): JournalSnapshot {
    val visits = lookVisits()
    val summaries = LookBooks.mapIndexed { index, book ->
        val item = JournalItemRef(
            book.id, SourceType.LOCAL, "look", book.title, coverUrl = null,
            itemKind = if (book.comic) ReadableItemKind.COMIC else ReadableItemKind.BOOK,
            format = if (book.comic) FormatType.CBZ else FormatType.EPUB,
        )
        val media = if (book.comic) JournalMediaType.COMIC else JournalMediaType.BOOK
        val sessions = visits.filter { it.book == index }.mapIndexed { number, visit ->
            val start = lookTime(visit.daysAgo, visit.hour, visit.minute)
            JournalReadingSession(
                "${book.id}-s$number", item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind,
                item.format, media, start, start + visit.minutes * Minute, visit.minutes * Minute,
                visit.from, visit.to, lookPage(book, visit.from), lookPage(book, visit.to), book.pages,
            )
        }.sortedBy(JournalReadingSession::startedAtEpochMillis)
        fun event(type: JournalReadingEventType, at: Long, from: Double, to: Double) = JournalReadingEvent(
            "${book.id}-${type.name}-$at", item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind,
            item.format, type, from, to, lookPage(book, from), lookPage(book, to), book.pages, at,
        )
        val events = buildList {
            sessions.firstOrNull()?.let { add(event(JournalReadingEventType.STARTED, it.startedAtEpochMillis, 0.0, it.toPercent ?: 0.0)) }
            sessions.drop(1).forEach { session ->
                add(event(JournalReadingEventType.CONTINUED, session.endedAtEpochMillis, session.fromPercent ?: 0.0, session.toPercent ?: 0.0))
            }
            sessions.lastOrNull()?.takeIf { it.toPercent == 100.0 }?.let { add(event(JournalReadingEventType.FINISHED, it.endedAtEpochMillis, 0.0, 100.0)) }
            // Marked as read on a server: a finish with no reading behind it.
            if (book.id == "moon") add(event(JournalReadingEventType.FINISHED, lookTime(50, 12, 0), 0.0, 100.0))
        }
        val entry = book.rating?.let { rating ->
            val at = events.last().occurredAtEpochMillis
            ItemJournalEntry(
                item.itemId, item.sourceType, item.libraryId, item.itemTitle, null, item.itemKind, item.format,
                rating, "", at, at,
            )
        }
        JournalItemSummary(item, events, sessions, entry = entry)
    }
    return JournalSnapshot(
        events = summaries.flatMap(JournalItemSummary::events),
        sessions = summaries.flatMap(JournalItemSummary::sessions),
        entries = summaries.mapNotNull(JournalItemSummary::entry),
        itemSummaries = summaries,
    )
}

private fun lookPage(book: LookBook, percent: Double): Int = (book.pages * percent / 100.0).toInt().coerceAtLeast(1)

private fun lookTime(daysAgo: Int, hour: Int, minute: Int): Long = Calendar.getInstance().apply {
    add(Calendar.DAY_OF_YEAR, -daysAgo)
    set(Calendar.HOUR_OF_DAY, hour)
    set(Calendar.MINUTE, minute)
    set(Calendar.SECOND, 0)
    set(Calendar.MILLISECOND, 0)
}.timeInMillis
