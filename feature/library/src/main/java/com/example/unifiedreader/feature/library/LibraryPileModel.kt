package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.comicVolumeLabel
import com.example.unifiedreader.core.model.isSeriesContainer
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
data class LibraryPileSeries(val read: List<Float>, val index: Int, private val total: Float = read.sum()) {
    val count: Int get() = read.size
    val unreadAfter: Int get() = (index + 1 until count).count { read[it] < 1f }

    /** The front issue may have newer progress than the snapshot from the shelves. */
    fun overallShare(current: Float): Float = ((total - read[index] + current) / count).coerceIn(0f, 1f)
}

/** What lies in the library's header. */
@Immutable
data class LibraryPile(
    val books: List<LibraryPileBook> = emptyList(),
    /** The books aren't known yet: the header keeps its height and shows quiet shapes. */
    val isLoading: Boolean = false,
    /** When the order changes, keep a cover the reader looked for or follow the new first book. */
    val keepFront: Boolean = true,
    val description: String = "In progress",
) {
    /** So many of them count as in progress: the reading order can put one in front that isn't begun. */
    val inProgress: Int get() = books.count { !it.isAdded }
}

/** An entry with what is known of it now. */
@Immutable
data class LibraryPileBook(
    val entry: LibraryPileEntry,
    val progress: ItemProgressSummary? = entry.progress,
    val pageCount: Int? = null,
    val timeLeftMillis: Long? = null,
    /** Set for the next book of the reading order that is under way: it has its own words and its own way in. */
    val order: LibraryReadingOrderCard? = null,
    /** Mixed piles give the whole issue number or the writer, even for long series. */
    val fullByline: Boolean = false,
    /** The reading order put it here, and it isn't in progress itself. */
    val isAdded: Boolean = false,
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
        detail(entry).run { copy(order = card, isAdded = known == null && !isStarted) }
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
    val series = book.entry.series?.takeIf { it.index in it.read.indices }
    val title = book.item.libraryPrimaryText()
    val line = book.order?.overline ?: book.item.placeLine(series, book.fullByline)
    val facts = book.facts(series)
    return LibraryPileWords(
        title = title,
        line = line,
        share = if (series != null && series.count > MostParts) series.overallShare(book.share) else book.share,
        series = series?.takeIf { it.count <= MostParts },
        facts = facts,
        action = book.order?.readLabel ?: when {
            book.item.isSeriesContainer() -> "Open"
            book.progress?.isComplete == true -> "Read again"
            book.isStarted -> "Continue"
            else -> "Read"
        },
        spoken = (listOfNotNull(title, line) + facts).joinToString(", "),
    )
}

private val LibraryPileBook.share: Float
    get() = if (progress?.isComplete == true) 1f else progress?.fraction?.coerceIn(0f, 1f) ?: 0f
private val LibraryPileBook.isStarted: Boolean get() = progress.readingStatus() == LibraryReadingStatus.IN_PROGRESS

private fun LibraryPileBook.facts(series: LibraryPileSeries?): List<String> {
    val left = when {
        !fullByline && series != null && series.count > MostParts -> series.position()
        isStarted && timeLeftMillis != null -> libraryReadingTimeLeftLabel(timeLeftMillis)
        else -> series?.waitingLabel(if (item.comicMetadata?.volumeNumber() != null) "volume" else "issue")
    }
    return when {
        progress?.isComplete == true -> listOfNotNull("Read", pageCount?.pagesLabel(), left)
        progress != null && isStarted -> listOfNotNull(progress.percentLabel, progress.shortPlace(), left)
        order?.thenLine != null -> listOf(order.thenLine)
        else -> listOfNotNull(if (series != null) "Up next" else "Not started", pageCount?.pagesLabel(), left)
    }
}

/** The author; for an issue, which one of how many. */
private fun ReadableItem.placeLine(series: LibraryPileSeries?, fullByline: Boolean): String? {
    val issue = issueLabel()
    return when {
        fullByline && kind == ReadableItemKind.COMIC && (series == null || issue == null) -> comicMetadata?.writers?.firstOrNull()
        series == null -> librarySecondaryText()
        !fullByline && series.count > MostParts -> issue?.label ?: librarySecondaryText()
        issue == null -> librarySecondaryText() ?: series.position()
        // A series that starts at number 100 has no "Issue 104 of 11".
        issue.number > series.count || series.count == 1 -> issue.label
        else -> "${issue.label} of ${series.count}"
    }
}

internal class IssueLabel(val label: String, val number: Int)

/** "Issue 4", or "Volume 3" for a manga; null when the comic has no plain number. */
internal fun ReadableItem.issueLabel(): IssueLabel? {
    val metadata = comicMetadata?.takeIf { kind == ReadableItemKind.COMIC }
    val volume = metadata?.volumeNumber()
    val number = metadata?.issueNumber?.trim()?.toFloatOrNull()?.takeIf { it > 0f && it % 1f == 0f }?.toInt()
    return when {
        volume != null -> volume.toIntOrNull()?.let { IssueLabel(comicVolumeLabel(formatCount(it)), it) }
        number != null -> IssueLabel("Issue ${formatCount(number)}", number)
        else -> null
    }
}

private fun LibraryPileSeries.position() = "${formatCount(index + 1)} of ${formatCount(count)}"

private fun LibraryPileSeries.waitingLabel(kind: String): String = when {
    count == 1 -> "The only $kind"
    unreadAfter > 0 -> "$unreadAfter more after it"
    index == count - 1 -> "The last one"
    read.all { it == 1f } -> "All $count read"
    else -> "The last unread"
}

internal fun Int.pagesLabel(): String? = when {
    this <= 0 -> null
    this == 1 -> "1 page"
    else -> "${formatCount(this)} pages"
}

/** A line in more parts than this is a row of dots, so show the series as a whole. */
private const val MostParts = 24
