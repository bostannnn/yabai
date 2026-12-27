package com.example.unifiedreader.feature.lists

import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.produceState
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.LibraryPile
import com.example.unifiedreader.feature.library.LibraryPileBook
import com.example.unifiedreader.feature.library.LibraryPileEntry
import com.example.unifiedreader.feature.library.LibraryPileMost
import com.example.unifiedreader.feature.library.LibraryPileSeries
import com.example.unifiedreader.feature.library.readingPaneWidth
import com.example.unifiedreader.feature.library.sortedInCanonicalSeriesIssueOrder
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** What the library knows beyond the books in this list. */
class ListPileFacts(
    val items: List<ReadableItem> = emptyList(),
    val progress: Map<String, ItemProgressSummary> = emptyMap(),
    val pages: Map<String, Int> = emptyMap(),
    val timeLeft: (ReadableItem, ItemProgressSummary) -> Long? = { _, _ -> null },
)

class ListPageLibrary(
    val facts: ListPileFacts = ListPileFacts(),
    val coverUrl: (ReadableItem, LibraryCoverImageVariant) -> String? = { _, _ -> null },
    val onVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit = { _, _ -> },
    val onDetails: ((ReadableItem) -> Unit)? = null,
)

/** The app's tools above the books. The same selection lives in the phone's bar and the wide page's row. */
data class ListPageRow(
    val menu: @Composable () -> Unit = {},
    val selection: @Composable () -> Unit = {},
    val onSelectableBooks: (Set<String>) -> Unit = {},
)

internal fun listPaneWidth(width: Dp, height: Dp, scale: Float, empty: Boolean): Dp? =
    if (empty) null else readingPaneWidth(width, height, scale)

@Composable
internal fun rememberListPile(name: String, books: List<UserListBook>, library: ListPileFacts): State<LibraryPile> =
    produceState(LibraryPile(isLoading = true, description = name), name, books, library) {
        value = withContext(Dispatchers.Default) { listPagePile(name, books, library) }
    }

/** The list's own order, including finished books. Filters only change the grid. */
internal fun listPagePile(name: String, books: List<UserListBook>, library: ListPileFacts = ListPileFacts()): LibraryPile {
    val next = books.nextToRead()
    val start = if (next == null) 0 else books.indexOf(next)
    val picked = books.indices.asSequence().map { books[(start + it) % books.size] }
        .filterNot(UserListBook::isMissing).distinctBy { it.item?.id }.take(LibraryPileMost).toList()
    val series = library.seriesFor(picked)
    val pile = picked.map { book ->
        val item = requireNotNull(book.item)
        val progress = book.progress
        val pages = library.pages[item.id] ?: progress?.pageCount ?: item.pageCount
        LibraryPileBook(
            entry = LibraryPileEntry(item, progress, progress?.lastReadAtEpochMillis ?: 0L, series[item.id]),
            progress = if (progress?.pageCount == null) progress?.copy(pageCount = pages) else progress,
            pageCount = pages,
            timeLeftMillis = progress?.takeUnless { it.isFinished }?.let { library.timeLeft(item, it) },
            fullByline = true,
        )
    }
    return LibraryPile(pile, keepFront = false, description = name)
}

/** A list can skip issues or mix series. Only the catalog knows the size and order of each series. */
private fun ListPileFacts.seriesFor(picked: List<UserListBook>): Map<String, LibraryPileSeries> {
    val keys = picked.mapNotNull { it.item?.seriesGroupKey() }.toSet()
    if (keys.isEmpty()) return emptyMap()
    val ids = picked.mapNotNull { it.item?.id }.toSet()
    val groups = items.asSequence().filter { it.seriesGroupKey() in keys }.groupBy { it.seriesGroupKey() }
    return buildMap {
        for (members in groups.values) {
            if (members.size < 2) continue
            val issues = members.sortedInCanonicalSeriesIssueOrder()
            val read = issues.map { item ->
                val saved = progress[item.id]
                if (saved?.isFinished == true) 1f else saved?.fraction?.coerceIn(0f, 1f) ?: 0f
            }
            val total = read.sum()
            issues.forEachIndexed { index, item -> if (item.id in ids) put(item.id, LibraryPileSeries(read, index, total)) }
        }
    }
}
