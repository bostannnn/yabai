package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.comicVolumeLabel
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.core.model.volumeNumber
import com.example.unifiedreader.journal.JournalSnapshot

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
data class LibraryPileSeries(
    val read: List<Float>,
    val index: Int,
    private val total: Float = read.sum(),
    val itemIds: List<String> = emptyList(),
    val savedAtEpochMillis: List<Long> = emptyList(),
    /** Other libraries can have their own active issue. Only the global order supplies unopened successors. */
    val readingByLibrary: Map<String, Pair<ReadableItem, ItemProgressSummary>> = emptyMap(),
) {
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
    /** All titles can have an extra unopened reading-order card. A named library counts its entire pile. */
    val inProgress: Int = books.size,
    val scope: LibraryView.Library? = null,
) {
    internal fun chipCount(sourceCount: Int?): Int = if (scope == null) sourceCount ?: inProgress else inProgress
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
    /** Look up the latest details only when a book enters the window. */
    private val detail: ((LibraryPileEntry) -> LibraryPileBook)? = null,
) {
    val item: ReadableItem get() = entry.item
    internal val resolved: LibraryPileBook by lazy { detail?.invoke(entry)?.copy(order = order) ?: this }
    internal val words by lazy { libraryPileWords(resolved) }
}

/** The pile of [entries], the reading order's book in front of them. No book lies there twice. */
fun libraryPileOf(
    entries: List<LibraryPileEntry>,
    order: LibraryReadingOrderCard?,
    isLoading: Boolean = false,
    journal: JournalSnapshot? = null,
    detail: ((LibraryPileEntry) -> LibraryPileBook)? = null,
): LibraryPile {
    val sorted = when {
        journal != null -> LibraryPileComputer().ordered(entries, journal)
        entries.size <= 1 -> entries
        else -> entries.inPileOrder(emptyMap())
    }
    return orderedLibraryPileOf(sorted, order, isLoading, detail = detail)
}

internal fun orderedLibraryPileOf(
    sorted: List<LibraryPileEntry>,
    readingOrder: LibraryReadingOrderCard?,
    isLoading: Boolean = false,
    scope: LibraryView.Library? = null,
    detail: ((LibraryPileEntry) -> LibraryPileBook)? = null,
): LibraryPile {
    val order = readingOrder?.takeIf { scope.includes(it.item) && it.item.setAside == null && it.progress?.setAside == null }
    val next = order?.item?.id
    val known = next?.let { id ->
        sorted.firstOrNull { it.item.id == id || it.series?.itemIds?.contains(id) == true }
    }
    val books = buildList {
        if (order != null) {
            val entry = known?.withFront(order.item, order.progress)
                ?: LibraryPileEntry(order.item, order.progress, order.progress?.lastReadAtEpochMillis ?: 0L)
            add(LibraryPileBook(entry, order = order, detail = detail))
        }
        sorted.forEach { entry ->
            if (entry !== known) entry.inScope(scope)?.let { add(LibraryPileBook(it, detail = detail)) }
        }
    }
    if (scope != null) return LibraryPile(books, isLoading, scope = scope)
    val extra = known == null && order?.progress.readingStatus() == LibraryReadingStatus.IN_PROGRESS
    return LibraryPile(books, isLoading, inProgress = sorted.size + if (extra) 1 else 0)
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
            series != null -> book.item.issueLabel()?.label?.let { "Read ${it.replaceFirstChar(Char::lowercase)}" } ?: "Read"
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
        else -> listOfNotNull(if (series == null) "Not started" else unopenedSeriesLabel, pageCount?.pagesLabel(), left)
    }
}

private val LibraryPileBook.unopenedSeriesLabel: String
    get() = if (order == null) "Next in series" else "Up next"

/** The author; for an issue, which one of how many. */
private fun ReadableItem.placeLine(series: LibraryPileSeries?, fullByline: Boolean): String? {
    val issue = issueLabel()
    return when {
        fullByline && kind == ReadableItemKind.COMIC && (series == null || issue == null) -> comicMetadata?.writers?.firstOrNull()
        series == null -> librarySecondaryText()
        !fullByline && series.count > MostParts -> issue?.label ?: librarySecondaryText()
        issue == null -> librarySecondaryText() ?: series.position()
        else -> issue.within(series.count)
    }
}

// A series that starts at number 100 has no "Issue 104 of 11".
private fun IssueLabel.within(count: Int): String =
    if (number == null || number > count || count == 1) label else "$label of $count"

internal class IssueLabel(val label: String, val number: Int?)

/** "Issue 4", or "Volume 3" for a manga; null when the comic has no plain number. */
internal fun ReadableItem.issueLabel(): IssueLabel? {
    val metadata = comicMetadata?.takeIf { kind == ReadableItemKind.COMIC }
    val volume = metadata?.volumeNumber()
    val number = metadata?.issueNumber?.trim()?.toFloatOrNull()?.takeIf { it > 0f && it % 1f == 0f }?.toInt()
    return when {
        volume != null -> {
            val ordinal = volume.toIntOrNull()
            IssueLabel(comicVolumeLabel(ordinal?.let(::formatCount) ?: volume), ordinal)
        }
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
