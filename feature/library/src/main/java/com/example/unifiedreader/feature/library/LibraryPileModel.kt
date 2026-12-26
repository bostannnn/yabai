package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.comicVolumeLabel
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.core.model.volumeNumber

/** One book of the library's pile: one you are reading, or the next issue of a series you are reading. */
@Immutable
data class LibraryPileEntry(
    val item: ReadableItem,
    /** Null for a next issue: nobody has opened it yet. */
    val progress: ItemProgressSummary?,
    /** When the book, or any issue of its series, was read last. */
    val lastReadAtEpochMillis: Long,
    /** The issue's place in its series; null for a book and for a comic on its own. */
    val series: LibraryPileSeries? = null,
)

/** A series in reading order, seen from the issue at [index]: how far each issue is read, from 0 to 1. */
@Immutable
data class LibraryPileSeries(val read: List<Float>, val index: Int) {
    val count: Int get() = read.size
    val unreadAfter: Int get() = read.drop(index + 1).count { share -> share < 1f }
}

/** What lies in the library's header. */
@Immutable
data class LibraryPile(
    val books: List<LibraryPileBook> = emptyList(),
    /** The books aren't known yet: the header keeps its height and shows quiet shapes. */
    val isLoading: Boolean = false,
)

/** An entry with what is known of it now. */
@Immutable
data class LibraryPileBook(
    val entry: LibraryPileEntry,
    val progress: ItemProgressSummary? = entry.progress,
    val pageCount: Int? = null,
    val timeLeftMillis: Long? = null,
    /** Set for the next book of the reading order that is under way: it has its own words and its own way in. */
    val order: LibraryReadingOrderCard? = null,
) {
    val item: ReadableItem get() = entry.item
}

/** So many books are kept on the pile; the others are in the list, under In progress. */
const val LibraryPileMost = 12

/** The pile of [entries], the reading order's book in front of them. No book lies there twice. */
fun libraryPileOf(
    entries: List<LibraryPileEntry>,
    order: LibraryReadingOrderCard?,
    isLoading: Boolean = false,
    detail: (LibraryPileEntry) -> LibraryPileBook = { entry -> LibraryPileBook(entry) },
): LibraryPile {
    val first = order?.let { card ->
        val known = entries.firstOrNull { it.item.id == card.item.id }
        val entry = known ?: LibraryPileEntry(card.item, card.progress, card.progress?.lastReadAtEpochMillis ?: 0L)
        detail(entry).copy(order = card)
    }
    val others = entries.filter { it.item.id != first?.item?.id }.take(LibraryPileMost - listOfNotNull(first).size)
    return LibraryPile(books = listOfNotNull(first) + others.map(detail), isLoading = isLoading)
}

/** What stands under the front cover, in the bar, and what TalkBack reads. */
@Immutable
internal data class LibraryPileWords(
    val title: String,
    /** The author, the issue, or the reading order it comes from. */
    val line: String?,
    /** How far the book is read. */
    val share: Float,
    /** The series the issue belongs to, for a line in parts; null for one unbroken line. */
    val series: LibraryPileSeries?,
    /** How far you are, where that is, and what is left: three at most. */
    val facts: List<String>,
    val action: String,
    val spoken: String,
)

internal fun libraryPileWords(book: LibraryPileBook): LibraryPileWords {
    val series = book.entry.series?.takeIf { it.count > 1 }
    val title = book.item.libraryPrimaryText()
    val line = book.order?.overline ?: book.item.placeLine(series)
    val facts = book.facts(series)
    return LibraryPileWords(
        title = title,
        line = line,
        share = book.share,
        series = series?.takeIf { it.count <= MostParts },
        facts = facts,
        action = book.order?.readLabel ?: if (book.isStarted) "Continue" else "Read",
        spoken = (listOfNotNull(title, line) + facts).joinToString(", "),
    )
}

private val LibraryPileBook.share: Float get() = progress?.fraction?.coerceIn(0f, 1f) ?: 0f
private val LibraryPileBook.isStarted: Boolean get() = share > 0f

private fun LibraryPileBook.facts(series: LibraryPileSeries?): List<String> {
    val left = timeLeftMillis?.takeIf { isStarted }?.let(::libraryReadingTimeLeftLabel) ?: series?.waitingLabel()
    return when {
        progress != null && isStarted -> listOfNotNull(progress.percentLabel, progress.shortPlace(), left)
        order?.thenLine != null -> listOf(order.thenLine)
        else -> listOfNotNull(if (series != null) "Up next" else "Not started", pageCount?.pagesLabel(), left)
    }
}

/** The author; for an issue, which one of how many. */
private fun ReadableItem.placeLine(series: LibraryPileSeries?): String? {
    val issue = issueLabel()
    return when {
        series == null -> librarySecondaryText()
        issue == null -> librarySecondaryText() ?: "${series.index + 1} of ${series.count}"
        // A series that starts at number 100 has no "Issue 104 of 11".
        issue.number > series.count -> issue.label
        else -> "${issue.label} of ${series.count}"
    }
}

private class IssueLabel(val label: String, val number: Int)

/** "Issue 4", or "Volume 3" for a manga; null when the comic has no plain number. */
private fun ReadableItem.issueLabel(): IssueLabel? {
    val metadata = comicMetadata?.takeIf { kind == ReadableItemKind.COMIC }
    val volume = metadata?.volumeNumber()
    val number = metadata?.issueNumber?.trim()?.toFloatOrNull()?.takeIf { it > 0f && it % 1f == 0f }?.toInt()
    return when {
        volume != null -> volume.toIntOrNull()?.let { IssueLabel(comicVolumeLabel(volume), it) }
        number != null -> IssueLabel("Issue $number", number)
        else -> null
    }
}

private fun LibraryPileSeries.waitingLabel(): String = when (val waiting = unreadAfter) {
    0 -> "The last one"
    else -> "$waiting more after it"
}

private fun Int.pagesLabel(): String? = when {
    this <= 0 -> null
    this == 1 -> "1 page"
    else -> "$this pages"
}

/** A line in more parts than this is a row of dots: the book's own share says more. */
private const val MostParts = 24
