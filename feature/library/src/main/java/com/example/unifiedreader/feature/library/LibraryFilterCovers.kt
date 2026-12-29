package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.State
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.facetLibraries
import com.example.unifiedreader.core.model.facetMetadata
import com.example.unifiedreader.core.model.libraryEraSlot
import com.example.unifiedreader.core.model.libraryPlaceCountry
import com.example.unifiedreader.ui.components.LoopJackets
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * The covers Filters and Search show beside a value: a value's first books, how many of a series are read, the books the
 * filters leave ([showing]) and the library's own cover. There is none where no covers can be drawn (a list's own
 * Filters): the values then stand alone.
 */
@Stable
class LibraryFilterCovers(
    internal val pool: List<ReadableItem>,
    private val isRead: (ReadableItem) -> Boolean = { false },
    internal val showing: () -> List<ReadableItem> = { emptyList() },
    val cover: @Composable (item: ReadableItem, modifier: Modifier) -> Unit,
) {
    private var index by mutableStateOf<LibraryCoverIndex?>(null)

    /** Sorts the books by their values, away from the frame that opens Filters: the covers' room is kept until then. */
    internal suspend fun prepare() {
        if (index == null) index = withContext(Dispatchers.Default) { LibraryCoverIndex.of(pool) }
    }

    internal fun books(panel: LibraryFilterPanel, value: String): List<ReadableItem> = index?.books(panel, value).orEmpty()

    /**
     * How many of a series are read, as long as all of it is in view: with other filters on, [shown] counts only the
     * books they leave, and the ones read may be among the others.
     */
    internal fun readCount(series: String, shown: Int?): Int =
        books(LibraryFilterPanel.Series, series).takeIf { it.size == shown }?.count(isRead) ?: 0
}

/** [LibraryFilterCovers] over the books in [pool]; null for an empty pool. */
@Composable
internal fun rememberLibraryFilterCovers(
    pool: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    // Fetches a cover the grid has not shown yet; here the covers tell the values apart.
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    showing: () -> List<ReadableItem> = { emptyList() },
): LibraryFilterCovers? {
    val progress by rememberUpdatedState(progressByItemId)
    val shown by rememberUpdatedState(showing)
    val fetch by rememberUpdatedState(onCoverVisible)
    return remember(pool, coverImageUrlProvider) {
        if (pool.isEmpty()) return@remember null
        LibraryFilterCovers(
            pool = pool,
            isRead = { book -> progress[book.id]?.isComplete == true },
            showing = { shown() },
        ) { item, modifier ->
            VisibleResolvedLibraryCover(item, coverImageUrlProvider, fetch, showReadBadge = false, modifier = modifier)
        }
    }
}

@Composable
internal fun PrepareLibraryFilterCovers(covers: LibraryFilterCovers?) {
    LaunchedEffect(covers) { covers?.prepare() }
}

/** The covers join a sheet one frame after its own rows, which hold their room: the frame that opens it stays short. */
@Composable
internal fun CoversAfterRows(content: @Composable () -> Unit) {
    val arrived = remember { mutableStateOf(false) }
    LaunchedEffect(Unit) {
        withFrameNanos { }
        arrived.value = true
    }
    CompositionLocalProvider(LocalCoversArrived provides arrived, content = content)
}

internal val LocalCoversArrived = compositionLocalOf<State<Boolean>> { mutableStateOf(true) }

/** The first of a value's books, or their room while they are still being sorted. */
@Composable
internal fun LibraryValueJackets(
    covers: LibraryFilterCovers,
    panel: LibraryFilterPanel,
    value: String,
    width: Dp,
    picked: Boolean = false,
    slots: Int = 2,
) {
    val books = if (LocalCoversArrived.current.value) covers.books(panel, value).take(slots) else emptyList()
    LoopJackets(count = books.size, width = width, slots = slots, picked = picked) { index, modifier ->
        books.getOrNull(index)?.let { covers.cover(it, modifier) }
    }
}

/** A library's books by the values its filters offer: three for each, and all of a series', oldest first. */
internal class LibraryCoverIndex private constructor(
    private val byPanel: Map<LibraryFilterPanel, Map<String, List<ReadableItem>>>,
) {
    fun books(panel: LibraryFilterPanel, value: String): List<ReadableItem> =
        byPanel[panel.coverPanel]?.get(value.lowercase()).orEmpty()

    companion object {
        const val PER_VALUE = 3

        fun of(pool: List<ReadableItem>): LibraryCoverIndex {
            val found = mutableMapOf<LibraryFilterPanel, MutableMap<String, MutableList<ReadableItem>>>()
            fun add(panel: LibraryFilterPanel, values: Iterable<String>, book: ReadableItem) {
                val byValue = found.getOrPut(panel) { mutableMapOf() }
                values.forEach { value ->
                    val books = byValue.getOrPut(value.lowercase()) { mutableListOf() }
                    if (panel == LibraryFilterPanel.Series || (books.size < PER_VALUE && books.lastOrNull() !== book)) books += book
                }
            }
            // The books with the fewest genres lead: a genre's covers are then the ones it says most about.
            pool.map { book -> book to book.facetMetadata() }.sortedBy { (_, about) -> about.genres.size }.forEach { (book, about) ->
                val places = about.tags + about.locations
                add(LibraryFilterPanel.Library, book.facetLibraries, book)
                add(LibraryFilterPanel.Genre, about.genres, book)
                val countries = places.mapNotNull(::libraryPlaceCountry)
                val periods = about.tags.mapNotNull { libraryEraSlot(it)?.label }
                add(LibraryFilterPanel.Tag, places + countries + periods, book)
                add(LibraryFilterPanel.Mood, about.moods, book)
                add(LibraryFilterPanel.Author, about.authors + about.writers, book)
                add(LibraryFilterPanel.Publisher, about.publishers, book)
                add(LibraryFilterPanel.Language, about.languages.map { libraryLanguageName(it) }, book)
                add(LibraryFilterPanel.Series, about.series.take(1), book)
            }
            val inOrder = compareBy<ReadableItem> { it.publishedYear ?: Int.MAX_VALUE }.thenBy { it.title.lowercase() }
            found[LibraryFilterPanel.Series]?.values?.forEach { it.sortWith(inOrder) }
            return LibraryCoverIndex(found)
        }
    }
}

/** Places and periods are tags sorted apart, so the three share one list. */
private val LibraryFilterPanel.coverPanel: LibraryFilterPanel
    get() = if (this == LibraryFilterPanel.SetIn || this == LibraryFilterPanel.When) LibraryFilterPanel.Tag else this
