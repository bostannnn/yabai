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
    private val readingStatusByItemId: Map<String, LibraryReadingStatus> = emptyMap(),
) {
    val items = books.distinctBy { it.id }.filter { it.supportsManualReadStatusAction() }

    private val source = items.firstOrNull()?.sourceType?.takeIf { type -> items.all { it.sourceType == type } }

    val caption = seriesKind?.let {
        "${formatCount(items.size)} started, unfinished ${it.countNoun(items.size)}"
    }

    private fun status(item: ReadableItem) = readingStatusByItemId[item.id] ?: progress[item.id].readingStatus()

    private val counts = items.groupingBy(::status).eachCount()
    val current = counts.keys.singleOrNull()

    fun choices(supports: (SourceType) -> Boolean): List<LibraryReadingStatus> = when {
        items.isEmpty() -> emptyList()
        source != null && supports(source) -> allStatuses
        else -> listOf(LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.FINISHED)
    }

    private fun changes(item: ReadableItem, to: LibraryReadingStatus): Boolean {
        val place = progress[item.id]
        val currentStatus = status(item)
        val setAside = currentStatus == LibraryReadingStatus.ON_HOLD || currentStatus == LibraryReadingStatus.DROPPED
        return when (to) {
            LibraryReadingStatus.NOT_STARTED -> setAside || place?.canReset() == true
            LibraryReadingStatus.IN_PROGRESS -> setAside && place.progressStatus() == LibraryReadingStatus.IN_PROGRESS
            else -> currentStatus != to
        }
    }

    private fun ItemProgressSummary.canReset() = isFinished || fraction > 0f || (currentPage ?: 0) > 0

    internal fun changeCount(to: LibraryReadingStatus) = items.count { changes(it, to) }

    fun targets(to: LibraryReadingStatus) = items.filter { changes(it, to) }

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
