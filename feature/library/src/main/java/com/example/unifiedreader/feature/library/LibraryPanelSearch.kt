package com.example.unifiedreader.feature.library

import androidx.compose.runtime.staticCompositionLocalOf
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibrarySearchIndex
import com.example.unifiedreader.core.model.LibrarySearchTagIndex
import com.example.unifiedreader.core.model.LibrarySearchTagSuggestion
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.ReadableItem
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.withContext

val LocalLibrarySearchDispatcher = staticCompositionLocalOf<CoroutineDispatcher> { Dispatchers.Default }

/** A new list, even an equal one, needs its own index. Never compare a whole catalog on the UI thread. */
class LibrarySearchCatalog(val items: List<ReadableItem>) {
    override fun equals(other: Any?): Boolean = other is LibrarySearchCatalog && items === other.items
    override fun hashCode(): Int = System.identityHashCode(items)
}

data class LibrarySearchRequest(
    val query: String,
    val catalog: LibrarySearchCatalog,
    val inSeries: Boolean,
    val sorting: LibraryTagSorting,
    val panels: List<LibraryFilterPanel>?,
)

class LibrarySearchFindings(
    val query: String,
    val items: List<ReadableItem>,
    val suggestions: List<LibrarySearchTagSuggestion>,
)

/** collectLatest cancels and joins the old reader before the next one extends either index. */
class LibraryPanelSearch(private val dispatcher: CoroutineDispatcher) {
    private var catalog: LibrarySearchCatalog? = null
    private lateinit var books: LibrarySearchIndex
    private var tags: LibrarySearchTagIndex? = null
    private var sorting: LibraryTagSorting? = null
    private var panels: List<LibraryFilterPanel>? = null

    suspend fun collect(requests: Flow<LibrarySearchRequest>, publish: (LibrarySearchFindings) -> Unit) {
        requests.collectLatest { request ->
            if (catalog != request.catalog) {
                catalog = request.catalog
                books = LibrarySearchIndex(request.catalog.items)
                tags = null
            }
            if (request.query.isNotBlank()) {
                val found = withContext(dispatcher) {
                    val items = if (request.inSeries) {
                        request.catalog.items.searchSeriesIssues(request.query) { ensureActive() }
                    } else {
                        books.search(request.query) { ensureActive() }
                    }
                    val suggestions = if (request.inSeries) {
                        emptyList()
                    } else {
                        tagIndex(request).suggestions(request.query) { ensureActive() }
                    }
                    LibrarySearchFindings(request.query, items, suggestions)
                }
                publish(found)
            }
        }
    }

    private fun tagIndex(request: LibrarySearchRequest): LibrarySearchTagIndex {
        val existing = tags
        if (existing != null && sorting == request.sorting && panels == request.panels) return existing
        sorting = request.sorting
        panels = request.panels
        return LibrarySearchTagIndex(request.catalog.items, request.sorting, request.panels).also { tags = it }
    }
}
