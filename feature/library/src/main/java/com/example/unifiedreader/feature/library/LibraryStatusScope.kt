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

    val caption = seriesKind?.let {
        val noun = if (items.size == 1) it.singular else it.plural.lowercase()
        "${formatCount(items.size)} started, unfinished $noun"
    }

    private fun setAside(item: ReadableItem) = progress[item.id]?.setAside ?: item.setAside

    private fun status(item: ReadableItem) = setAside(item) ?: progress[item.id].progressStatus()

    private val counts = items.groupingBy(::status).eachCount()
    val current = counts.keys.singleOrNull()

    fun choices(supports: (SourceType) -> Boolean): List<LibraryReadingStatus> = when {
        items.isEmpty() -> emptyList()
        source != null && supports(source) -> allStatuses
        else -> listOf(LibraryReadingStatus.NOT_STARTED, LibraryReadingStatus.FINISHED)
    }

    private fun changes(item: ReadableItem, to: LibraryReadingStatus): Boolean {
        val place = progress[item.id]
        return when (to) {
            LibraryReadingStatus.NOT_STARTED -> setAside(item) != null || place?.canReset() == true
            LibraryReadingStatus.IN_PROGRESS -> setAside(item) != null && place.progressStatus() == LibraryReadingStatus.IN_PROGRESS
            else -> status(item) != to
        }
    }

    private fun ItemProgressSummary.canReset() = isFinished || fraction > 0f || (currentPage ?: 0) > 0

    internal fun changeCount(to: LibraryReadingStatus) = items.count { changes(it, to) }

    fun targets(to: LibraryReadingStatus) = items.filter { changes(it, to) }.map { item ->
        val held = setAside(item)
        if (held == item.setAside) item else item.copy(setAside = held)
    }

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
