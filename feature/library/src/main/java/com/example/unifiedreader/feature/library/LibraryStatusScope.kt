package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.supportsManualReadStatusAction

/** The exact books behind the displayed value, counts and subsequent write. Never send a synthetic root. */
class LibraryStatusScope(
    books: List<ReadableItem>,
    val progress: Map<String, ItemProgressSummary>,
    private val seriesKind: LibrarySeriesKind? = null,
) {
    val items = books.distinctBy { it.id }.filter { it.supportsManualReadStatusAction() }

    private val source = items.firstOrNull()?.sourceType?.takeIf { type -> items.all { it.sourceType == type } }

    /** The server batch path skips unopened and completed books, even when explicitly selected. */
    fun canBatch(targets: List<ReadableItem>): Boolean = seriesKind != null ||
        (targets.size > 1 && targets.all { progress[it.id].progressStatus() == LibraryReadingStatus.IN_PROGRESS })

    val caption = seriesKind?.let {
        val noun = if (items.size == 1) it.singular else it.plural.lowercase()
        "${formatCount(items.size)} started, unfinished $noun"
    }

    private fun status(item: ReadableItem) = progress[item.id]?.readingStatus() ?: item.setAside ?: LibraryReadingStatus.NOT_STARTED

    private val counts = items.groupingBy(::status).eachCount()
    val current = counts.keys.singleOrNull()

    fun choices(supports: (SourceType) -> Boolean): List<LibraryReadingStatus> = when {
        items.isEmpty() -> emptyList()
        source != null && supports(source) -> allStatuses
        else -> listOf(LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.FINISHED)
    }

    private fun changes(from: LibraryReadingStatus, to: LibraryReadingStatus): Boolean =
        if (to == LibraryReadingStatus.IN_PROGRESS) from == LibraryReadingStatus.ON_HOLD || from == LibraryReadingStatus.DROPPED
        else from != to

    internal fun changeCount(to: LibraryReadingStatus) = counts.entries.sumOf { (from, n) -> if (changes(from, to)) n else 0 }

    fun targets(to: LibraryReadingStatus) = items.filter { changes(status(it), to) }

    companion object {
        private val allStatuses = listOf(
            LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.IN_PROGRESS,
            LibraryReadingStatus.ON_HOLD, LibraryReadingStatus.DROPPED, LibraryReadingStatus.FINISHED,
        )

        fun series(issues: List<ReadableItem>, progress: Map<String, ItemProgressSummary>) = LibraryStatusScope(
            issues.filter { progress[it.id].progressStatus() == LibraryReadingStatus.IN_PROGRESS },
            progress, librarySeriesKind(issues),
        )
    }
}

class LibraryStatusActions(
    val supports: (SourceType) -> Boolean = { false },
    val resolveSeries: suspend (List<ReadableItem>) -> LibraryStatusScope? = { null },
    val change: (LibraryStatusScope, LibraryReadingStatus) -> Unit = { _, _ -> },
)
