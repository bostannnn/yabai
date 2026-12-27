package com.example.unifiedreader.feature.library

import androidx.compose.foundation.gestures.FlingBehavior
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppCoverPileState
import com.example.unifiedreader.ui.components.rememberAppCoverPileState
import com.example.unifiedreader.ui.components.restock
import kotlinx.coroutines.flow.first

/** What the window keeps free around the library: the status bar and a cutout. The colour goes on under them. */
val LocalLibraryEdges = staticCompositionLocalOf { PaddingValues() }

/** The library's list over the books you are reading: everything the header, the list and the bar share. */
@Stable
internal class LibraryFoldPage(
    val fold: LibraryFoldState,
    val fling: FlingBehavior,
    val metrics: LibraryFoldMetrics,
    val reading: LibraryPiledBooks,
)

/** The books you are reading as they lie on each other, and what is done with the one in front. */
@Stable
internal class LibraryPiledBooks(
    val pile: AppCoverPileState,
    private val shown: LibraryPile,
    private val open: LibraryPileOpen,
) {
    val books: List<LibraryPileBook> get() = shown.books
    val isLoading: Boolean get() = shown.isLoading
    val description: String get() = shown.description
    val words = books.map(::libraryPileWords)
    val front: LibraryPileBook? get() = books.getOrNull(pile.settled)
    val content: LibraryFoldContent get() = if (books.isEmpty() && !isLoading) LibraryFoldContent.Line else LibraryFoldContent.Books

    fun readFront() {
        front?.let { book -> book.order?.onRead?.invoke() ?: open.read(book.item) }
    }

    fun showDetails() {
        front?.let { open.details(it.item) }
    }

    /** The books whose words can be seen: the one in front and its two neighbours. */
    fun near(): List<Int> = listOf(pile.front - 1, pile.front, pile.front + 1).map { book ->
        if (books.size > 2) book.mod(books.size) else book
    }.filter { it in books.indices }.distinct()
}

/** What a tap and a long press on the front cover do. */
internal class LibraryPileOpen(val read: (ReadableItem) -> Unit, val details: (ReadableItem) -> Unit)

/** Which cover is pressed or has the keyboard, for the layer behind the list. */
internal class LibraryPileTouch {
    var pressed by mutableStateOf(false)
    var focused by mutableStateOf(false)

    /** Where the front cover is on the screen, for the page of its book to grow out of. */
    var jacket by mutableStateOf<BookJacket?>(null)
}

/** Whether this window is too low for the books and the list together. */
@Composable
internal fun libraryStartsWithListUp(): Boolean = libraryStartsUp(LocalWindowInfo.current.containerDpSize.height)

@Composable
internal fun rememberLibraryFoldPage(
    reading: LibraryPiledBooks,
    grid: LazyGridState,
    width: Dp,
    height: Dp,
    held: Boolean,
    leadingRoom: Dp,
): LibraryFoldPage {
    val statusBar = LocalLibraryEdges.current.calculateTopPadding()
    // The bar for the picked books takes room from the page. The covers keep their size while they make way for it.
    val open = remember(width) { arrayOf(height) }
    if (!held) open[0] = height
    val room = open[0]
    val fontScale = LocalDensity.current.fontScale
    val metrics = remember(width, room, statusBar, fontScale, reading.content, leadingRoom) {
        libraryFoldMetrics(width, room + statusBar, statusBar, fontScale, reading.content).copy(leadingRoom = leadingRoom)
    }
    val fold = rememberLibraryFold(grid, metrics.range, held)
    val fling = rememberLibraryFoldFling(fold)
    return remember(fold, fling, metrics, reading) { LibraryFoldPage(fold, fling, metrics, reading) }
}

@Composable
internal fun rememberLibraryPiledBooks(
    pile: LibraryPile,
    onRead: (ReadableItem) -> Unit,
    onDetails: (ReadableItem) -> Unit,
): LibraryPiledBooks {
    val shown = remember { ShownPile(pile.books) }
    val books = rememberAppCoverPileState(shown.books.size)
    // The books keep their places while a finger is on them. After that the front one stays in front if it was
    // looked for; the first one makes room for whatever was read since.
    LaunchedEffect(pile.books, pile.keepFront) {
        snapshotFlow { books.isMoving }.first { moving -> !moving }
        shown.replace(pile.books, books, pile.keepFront)
    }
    val read by rememberUpdatedState(onRead)
    val details by rememberUpdatedState(onDetails)
    return remember(books, shown.books, pile.isLoading, pile.description) {
        LibraryPiledBooks(
            books, pile.copy(books = shown.books, isLoading = pile.isLoading && shown.books.isEmpty()),
            LibraryPileOpen(read = { read(it) }, details = { details(it) }),
        )
    }
}

/** The books as they lie there, which can be a moment behind the library's. */
@Stable
private class ShownPile(books: List<LibraryPileBook>) {
    var books by mutableStateOf(books)
        private set

    fun replace(next: List<LibraryPileBook>, pile: AppCoverPileState, keepFront: Boolean) {
        val ids = next.map { it.item.id }
        val frontBook = books.getOrNull(pile.settled)
        val finished = !keepFront && frontBook?.progress?.isComplete != true &&
            next.getOrNull(pile.settled)?.progress?.isComplete == true
        if (finished || ids != books.map { it.item.id }) {
            val front = frontBook?.item?.id?.takeIf { keepFront && pile.settled > 0 }
            pile.restock(next.size, front = ids.indexOf(front).coerceAtLeast(0))
        }
        books = next
    }
}
