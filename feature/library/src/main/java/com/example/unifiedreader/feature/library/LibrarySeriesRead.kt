package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem

/** What the page of a series says of the issue to read: on its button, under its title and on the issue's cover. */
@Immutable
class LibrarySeriesRead internal constructor(
    val item: ReadableItem,
    /** "Read issue 5". */
    val action: String,
    /** "Issue 5 is next · 7 more after it". */
    val line: String,
    private val state: String?,
    private val detail: String?,
) {
    /** What the issue's cover says in the grid; a small one has no room for more than a word or two. */
    internal fun mark(size: LibraryCoverSize): String? =
        if (size <= LibraryCoverSize.Small) state else state?.let { listOfNotNull(it, detail).joinToString(" · ") }
}

/** The [issues] of a series are in reading order. The issue is the one its stack shows in front, see [librarySeriesFront]. */
fun librarySeriesRead(
    issues: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    pageCountByItemId: Map<String, Int> = emptyMap(),
): LibrarySeriesRead? {
    val item = if (issues.isEmpty()) return null else librarySeriesFront(issues, progressByItemId)
    val progress = progressByItemId[item.id]
    val number = item.issueLabel()?.label
    val name = number ?: itemSeriesBrowsePrimaryText(item)
    // "Issue 5" is a word in a sentence, a title is a name.
    val called = number?.replaceFirstChar(Char::lowercase) ?: name
    val started = progress?.takeIf { it.readingStatus() == LibraryReadingStatus.IN_PROGRESS }
    val place = if (started == null) "$name is next" else "$name is ${started.percentLabel} read"
    return if (progress?.setAside != null) {
        val action = if (progress.hasStarted) "Continue $called" else "Read $called"
        LibrarySeriesRead(item, action, "$name · ${progress.setAside.label}", state = null, detail = null)
    } else if (issues.all { progressByItemId[it.id]?.isComplete == true }) LibrarySeriesRead(
        item = item,
        action = "Read $called again",
        line = if (issues.size == 1) "$name is read" else "All ${formatCount(issues.size)} read",
        state = null, detail = null,
    ) else LibrarySeriesRead(
        item = item,
        action = if (started == null) "Read $called" else "Continue $called",
        line = listOfNotNull(place, issues.waitingAfter(item, progressByItemId)).joinToString(" · "),
        state = if (started == null) "Up next" else "Reading",
        detail = if (started == null) pageCountByItemId.pageCountOf(item)?.pagesLabel() else started.percentLabel,
    )
}

/** "7 more after it", "the last one", "2 more unread" when only earlier ones wait; nothing for an issue on its own. */
private fun List<ReadableItem>.waitingAfter(item: ReadableItem, progress: Map<String, ItemProgressSummary>): String? {
    val at = indexOf(item)
    val after = (at + 1 until size).count { progress[this[it].id]?.isComplete != true }
    return when {
        size == 1 -> null
        after > 0 -> "${formatCount(after)} more after it"
        at == lastIndex -> "the last one"
        (0 until at).any { progress[this[it].id]?.isComplete != true } ->
            "${formatCount((0 until at).count { progress[this[it].id]?.isComplete != true })} more unread"
        else -> "the last unread"
    }
}
