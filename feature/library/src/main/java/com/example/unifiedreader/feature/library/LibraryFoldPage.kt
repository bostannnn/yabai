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
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.unit.Density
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
    /** The list alone covers the header and the bar: [LibraryListSheet.at] is where it lies now. */
    val sheet: LibraryListSheet,
    /** First sync keeps the short header but has no empty-state message yet. */
    val waitingForGrid: Boolean,
) {
    /** From the bar to the top of a list alone. */
    val rise: Dp get() = LibraryFoldBar - sheet.top
    val pilePose: Float get() = if (sheet.cover.preview) 0f else fold.pose

    /** How far the sheet is drawn from where the grid's scroll has put it, in pixels. */
    fun lift(density: Density): Float = with(density) { sheet.at(this).y - LibraryFoldBar.toPx() - fold.listTop }
}

/** A grip pull reveals the open header even if the results have scrolled several screens. */
internal fun Density.foldRest(cover: LibrarySheetCover, range: Int, listTop: Int) =
    Offset(0f, LibraryFoldBar.toPx() + if (cover.preview) range else listTop)

/** The viewport's bottom in grid coordinates. Undo the extra measured height and the sheet's translation. */
internal fun libraryFoldContentBottom(height: Float, hangs: Int, lift: Float): Float = height - hangs - lift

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

    val bookCount: Int get() = books.size
    val words = object : AbstractList<LibraryPileWords>() {
        override val size: Int get() = books.size
        override fun get(index: Int): LibraryPileWords = books[index].words
    }
    val front: LibraryPileBook? get() = books.getOrNull(pile.settled)
    /** Nothing is in progress, and that is known. */
    val isEmpty: Boolean get() = books.isEmpty() && !isLoading
    val content: LibraryFoldContent
        get() = when {
            isEmpty -> LibraryFoldContent.Line
            bookCount > 1 || isLoading -> LibraryFoldContent.Pile
            else -> LibraryFoldContent.Books
        }

    fun readFront() {
        front?.let(::read)
    }

    fun read(book: LibraryPileBook) =
        book.order?.onRead?.invoke() ?: openLibraryBook(book.item, book.resolved.progress, open.again, open.read)

    fun showDetails() {
        front?.let(::showDetails)
    }

    fun showDetails(book: LibraryPileBook) = open.details(book.item)

    /** The books whose words can be seen: the one in front and its two neighbours. */
    fun near(): List<Int> = listOf(pile.front - 1, pile.front, pile.front + 1).map { book ->
        if (books.size > 2) book.mod(books.size) else book
    }.filter { it in books.indices }.distinct()
}

/** What a tap and a long press on the front cover do. */
internal class LibraryPileOpen(
    val read: (ReadableItem) -> Unit,
    val details: (ReadableItem) -> Unit,
    val again: (ReadableItem) -> Unit,
)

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
    busy: Boolean,
    cover: LibrarySheetCover,
    gridLoading: Boolean,
): LibraryFoldPage {
    val statusBar = LocalLibraryEdges.current.calculateTopPadding()
    // The bar for the picked books takes room from the page. The covers keep their size while they make way for it.
    val open = remember(width) { arrayOf(height) }
    if (!busy) open[0] = height
    val room = open[0]
    val fontScale = LocalDensity.current.fontScale
    val metrics = remember(width, room, statusBar, fontScale, reading.content) {
        libraryFoldMetrics(width, room + statusBar, statusBar, fontScale, reading.content)
    }
    val fold = rememberLibraryFold(grid, metrics.range, busy, cover)
    val fling = rememberLibraryFoldFling(fold)
    val top = librarySheetTop()
    val sheet = remember(fold, cover, top) {
        LibraryListSheet(cover, top) { foldRest(cover, fold.range, fold.listTop) }
    }
    LendListSheet(sheet)
    val waitingForGrid = gridLoading && reading.isEmpty
    return remember(fold, fling, metrics, reading, sheet, waitingForGrid) {
        LibraryFoldPage(fold, fling, metrics, reading, sheet, waitingForGrid)
    }
}

@Composable
internal fun rememberLibraryPiledBooks(
    pile: LibraryPile,
    onRead: (ReadableItem) -> Unit,
    onDetails: (ReadableItem) -> Unit,
): LibraryPiledBooks {
    val shown = rememberSaveable(
        saver = Saver<ShownPile, String>(
            save = { it.frontId() },
            restore = { ShownPile(pile.books, it) },
        ),
    ) { ShownPile(pile.books) }
    val books = rememberAppCoverPileState(shown.books.size)
    shown.settled = { books.settled }
    // The books keep their places while a finger is on them. After that the front one stays in front if it was
    // looked for; the first one makes room for whatever was read since.
    LaunchedEffect(pile.books, pile.keepFront) {
        snapshotFlow { books.isMoving }.first { moving -> !moving }
        shown.replace(pile.books, pile.keepFront)?.let { books.restock(pile.books.size, it) }
    }
    val again by rememberUpdatedState(LocalLibraryReadAgain.current)
    val read by rememberUpdatedState(onRead)
    val details by rememberUpdatedState(onDetails)
    return remember(books, shown.books, pile.isLoading, pile.description) {
        LibraryPiledBooks(
            books, pile.copy(books = shown.books, isLoading = pile.isLoading && shown.books.isEmpty()),
            LibraryPileOpen(read = { read(it) }, details = { details(it) }, again = { again(it) }),
        )
    }
}

/** The books as they lie there, which can be a moment behind the library's. */
@Stable
internal class ShownPile(books: List<LibraryPileBook>, private var restored: String? = null) {
    var books by mutableStateOf(books)
        private set
    var settled: () -> Int = { 0 }

    private var selectedId: String? = null
    private var placedAt = 0

    /** A turn selects a book. Restocking can put that same book at zero without clearing the selection. */
    fun frontId(): String? {
        val index = settled()
        return restored ?: if (index == placedAt) selectedId else books.getOrNull(index)?.item?.id
    }

    /** A rotation can show an empty loading pile first. Only the first populated pile takes the saved issue. */
    fun replace(next: List<LibraryPileBook>, keepFront: Boolean): Int? {
        val index = settled()
        val finished = !keepFront && books.getOrNull(index)?.progress?.isComplete != true &&
            next.getOrNull(index)?.progress?.isComplete == true
        val saved = restored?.takeIf { next.isNotEmpty() }
        val changed = books.size != next.size || books.indices.any { books[it].item.id != next[it].item.id }
        val target = if (saved != null || finished || changed) {
            val wanted = saved ?: frontId()?.takeIf { keepFront }
            val found = next.indexOfFirst { it.item.id == wanted }
            selectedId = wanted?.takeIf { found >= 0 }
            placedAt = found.coerceAtLeast(0)
            placedAt
        } else null
        if (saved != null) restored = null
        books = next
        return target
    }
}
