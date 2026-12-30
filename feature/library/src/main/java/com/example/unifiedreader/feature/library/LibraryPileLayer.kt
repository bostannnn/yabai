package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppCoverPile
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.appCoverPileWindow
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * What lies behind the library's list: the deep colour of the book in front, the pile, and the words under it. It
 * takes no touches and says nothing to TalkBack; both are [LibraryPileWindow]'s, which scrolls with the list. The
 * list's position is only read in layer blocks and while drawing, so a scroll neither composes nor measures here.
 */
@Composable
internal fun LibraryPileLayer(
    page: LibraryFoldPage,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    touch: LibraryPileTouch,
) {
    val metrics = page.metrics
    val reading = page.reading
    Box(Modifier.fillMaxSize().clearAndSetSemantics {}) {
        val tones = pileTones(reading, coverImageUrlProvider)
        LendLibraryGround(reading.pile, if (reading.isLoading) mapOf(0 to null) else tones, stays = true)
        LendSheetEdge { page.sheet.at(this) }
        if (LocalAppBackLayer.current == null) {
            val ground = Modifier.libraryPushedGround(page.sheet::at)
            LibraryGround(reading.pile, tones.known(), ground) {
                Size(size.width, page.sheet.at(this).y + LibraryListRadius.toPx())
            }
        }
        val books = Modifier.fillMaxSize().libraryPushedBooks { page.sheet.at(this).y }
        Box(books.graphicsLayer {
            alpha = page.fold.presence()
            compositingStrategy = CompositingStrategy.ModulateAlpha
        }) {
            val place = Modifier.padding(top = metrics.coverTop).fillMaxWidth().height(metrics.cover.height)
                .libraryFoldedCover(metrics, { page.fold.pose }, metrics::coverAt)
            when {
                reading.books.isNotEmpty() -> {
                    PiledBooks(reading, metrics, touch, { page.fold.pose }, coverImageUrlProvider, onCoverVisible, place)
                    PileWordsLayer(page) { SweptWords(reading, metrics) }
                }
                reading.isLoading -> {
                    QuietPile(metrics, place)
                    PileWordsLayer(page) { QuietWords(metrics) }
                }
                page.waitingForGrid -> Unit
                else -> PileWordsLayer(page) { BareWords(metrics, OpenAnything) }
            }
        }
        Spacer(Modifier.fillMaxSize().libraryPushedList().listShade(page))
    }
}

/** The pile itself, [folded] so far into its small place: the neighbours gather behind the front cover on the way. */
@Composable
internal fun PiledBooks(
    reading: LibraryPiledBooks,
    place: LibraryPilePlace,
    touch: LibraryPileTouch,
    folded: () -> Float,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    modifier: Modifier = Modifier,
) {
    val size = if (touch.pressed) AppMotion.pressedScale else 1f
    val press by animateFloatAsState(size, AppMotion.spatial(), label = "pilePress")
    val spread = LocalLibrarySpread.current
    AppCoverPile(
        reading.pile, place.cover,
        modifier.graphicsLayer {
            scaleX = press
            scaleY = press
            compositingStrategy = CompositingStrategy.ModulateAlpha
        },
        gathered = { folded() * 2 },
        isAway = { index -> index == reading.pile.settled && touch.jacket?.place?.isLifted == true },
        // A book that just left still has its place until the pile is laid out again.
        coverAlpha = { index -> reading.books.getOrNull(index)?.let { spread?.pileAlpha(it.item.id) } ?: 1f },
    ) { index -> PiledBook(reading, index, touch, coverImageUrlProvider, onCoverVisible) }
}

/** The words of the book in front and of its neighbours, each beside its cover. */
@Composable
internal fun SweptWords(reading: LibraryPiledBooks, place: LibraryPilePlace) {
    reading.near().forEach { index ->
        key(index) {
            Column(Modifier.sweptWith(reading.pile, index, WordsTravel), horizontalAlignment = Alignment.CenterHorizontally) {
                BookWords(reading.words[index], place)
                if (reading.bookCount > 1) LibraryPileHint(index, reading.bookCount, wide = false)
            }
        }
    }
}

/** The shade that the list throws on the books behind it, deeper the further it has come up. */
private fun Modifier.listShade(page: LibraryFoldPage): Modifier = drawBehind {
    val edge = page.sheet.at(this).y
    val from = edge - ShadeReach.toPx()
    val to = edge + LibraryListRadius.toPx()
    val shade = Color.Black.copy(alpha = ShadeOpen + (ShadeUp - ShadeOpen) * page.fold.pose)
    drawRect(Brush.verticalGradient(listOf(Color.Transparent, shade), from, to), Offset(0f, from), Size(size.width, to - from))
}

/** The colours of the books' covers, null while one isn't read yet; slate where no book lies. */
@Composable
internal fun pileTones(
    reading: LibraryPiledBooks,
    provider: (ReadableItem, LibraryCoverImageVariant) -> String?,
): Map<Int, LoopCoverTones?> {
    if (reading.books.isEmpty()) return mapOf(0 to loopCoverTones(null))
    return pileToneWindow(reading.pile.front, reading.books.size) { index ->
        val item = reading.books[index].item
        key(item.id) { pileTones(item, provider) }
    }
}

internal inline fun pileToneWindow(
    front: Int, count: Int, toneAt: (Int) -> LoopCoverTones?,
): Map<Int, LoopCoverTones?> = appCoverPileWindow(front, count).associateWith(toneAt)

@Composable
internal fun pileTones(item: ReadableItem, provider: (ReadableItem, LibraryCoverImageVariant) -> String?): LoopCoverTones? =
    key(LocalLibraryCoverGeneration.current) {
        val cover = rememberLibraryCoverSwatches(item, provider)
        // The drawn jacket's own ink would be another book's colour while the cover is still being read.
        remember(cover, item) { if (cover.loading) null else loopCoverTones(cover.swatches ?: generatedJacketSwatches(item)) }
    }

/** Slate until the cover is read. */
internal fun Map<Int, LoopCoverTones?>.known(): Map<Int, LoopCoverTones> = mapValues { it.value ?: loopCoverTones(null) }

@Composable
private fun BoxScope.PiledBook(
    reading: LibraryPiledBooks,
    index: Int,
    touch: LibraryPileTouch,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
) {
    val item = reading.books.getOrNull(index)?.item ?: return
    val jacket = rememberBookJacket(item.id, "pile")
    val front = reading.pile.settled == index
    if (front) SideEffect { touch.jacket = jacket }
    VisibleResolvedLibraryCover(
        item = item,
        coverImageUrlProvider = coverImageUrlProvider,
        onCoverVisible = onCoverVisible,
        imageVariant = LibraryCoverImageVariant.GridLarge,
        modifier = Modifier.fillMaxSize().pileLanding(reading, index).then(if (front) jacket.modifier else Modifier),
        showReadBadge = false,
    )
    if (front && touch.focused) {
        Box(Modifier.matchParentSize().border(FocusRing, LocalLoopColors.current.coverInk, AppCoverShape.shape))
    }
}

/** The places of the covers while the books are read from the device. */
@Composable
internal fun QuietPile(metrics: LibraryPilePlace, modifier: Modifier = Modifier) {
    val ink = LocalLoopColors.current.coverInk
    Spacer(
        modifier.drawBehind {
            val cover = Size(metrics.cover.width.toPx(), metrics.cover.height.toPx())
            val corner = CornerRadius(QuietCorner.toPx())
            fun place(aside: Float, scale: Float, alpha: Float) {
                val place = Size(cover.width * scale, cover.height * scale)
                val start = Offset(center.x + aside * cover.width - place.width / 2, center.y - place.height / 2)
                drawRoundRect(ink, start, place, corner, alpha = alpha)
            }
            place(-NeighbourAside, NeighbourSize, QuietNeighbour)
            place(NeighbourAside, NeighbourSize, QuietNeighbour)
            place(0f, 1f, QuietAlpha)
        },
    )
}

/** The list's round upper edge. */
internal val LibraryListRadius = 28.dp
private val ShadeReach = 44.dp
private const val ShadeOpen = 0.22f
private const val ShadeUp = 0.4f
private val WordsTravel = 130.dp
private val FocusRing = 3.dp
private const val NeighbourAside = 0.6f
internal const val NeighbourSize = 0.8f
internal const val QuietAlpha = 0.14f
private const val QuietNeighbour = 0.08f
private val QuietCorner = 6.dp
