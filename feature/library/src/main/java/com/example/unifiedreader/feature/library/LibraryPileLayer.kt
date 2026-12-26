package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.key.key
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppCoverPile
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.LoopCoverField
import com.example.unifiedreader.ui.components.LoopCoverTones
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
    val tones = page.books.map { book -> key(book.item.id) { pileTones(book.item, coverImageUrlProvider) } }
    Box(Modifier.fillMaxSize().clearAndSetSemantics {}) {
        LoopCoverField(
            page.pile, tones.ifEmpty { listOf(loopCoverTones(null)) },
            Modifier.underLibraryEdges().aboveTheList(page.fold),
        )
        Box(Modifier.fillMaxSize().graphicsLayer {
            alpha = page.fold.presence()
            compositingStrategy = CompositingStrategy.ModulateAlpha
        }) {
            val place = Modifier.padding(top = LibraryFoldMetrics.CoverTop).fillMaxWidth().height(metrics.cover.height)
                .libraryFoldedCover(page.fold, metrics)
            when {
                page.books.isNotEmpty() -> {
                    val size = if (touch.pressed) AppMotion.pressedScale else 1f
                    val press by animateFloatAsState(size, AppMotion.spatial(), label = "pilePress")
                    AppCoverPile(
                        page.pile, metrics.cover,
                        place.graphicsLayer {
                            scaleX = press
                            scaleY = press
                            compositingStrategy = CompositingStrategy.ModulateAlpha
                        },
                        gathered = { page.fold.pose * 2 },
                    ) { index -> PiledBook(page, index, touch, coverImageUrlProvider, onCoverVisible) }
                    PileWordsLayer(page) {
                        page.near().forEach { index ->
                            key(index) { BookWords(page.words[index], metrics, Modifier.sweptWith(page.pile, index, WordsTravel)) }
                        }
                    }
                }
                page.isLoading -> {
                    QuietPile(metrics, place)
                    PileWordsLayer(page) { QuietWords(metrics) }
                }
                else -> PileWordsLayer(page) { BareWords(metrics) }
            }
        }
        Spacer(Modifier.fillMaxSize().listShade(page.fold))
    }
}

/** The shade that the list throws on the books behind it, deeper the further it has come up. */
private fun Modifier.listShade(fold: LibraryFoldState): Modifier = drawBehind {
    val edge = LibraryFoldBar.toPx() + fold.listTop
    val from = edge - ShadeReach.toPx()
    val to = edge + LibraryListRadius.toPx()
    val shade = Color.Black.copy(alpha = ShadeOpen + (ShadeUp - ShadeOpen) * fold.pose)
    drawRect(Brush.verticalGradient(listOf(Color.Transparent, shade), from, to), Offset(0f, from), Size(size.width, to - from))
}

@Composable
private fun pileTones(item: ReadableItem, provider: (ReadableItem, LibraryCoverImageVariant) -> String?): LoopCoverTones =
    key(LocalLibraryCoverGeneration.current) {
        val cover = rememberLibraryCoverSwatches(item, provider)
        // Slate until the cover is read. The drawn jacket's own ink would be another book's colour.
        remember(cover, item) { loopCoverTones(cover.swatches ?: if (cover.loading) null else generatedJacketSwatches(item)) }
    }

@Composable
private fun BoxScope.PiledBook(
    page: LibraryFoldPage,
    index: Int,
    touch: LibraryPileTouch,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
) {
    val item = page.books.getOrNull(index)?.item ?: return
    val jacket = remember(item.id) { BookJacket(item.id) }
    val front = page.pile.settled == index
    if (front) SideEffect { touch.jacket = jacket }
    VisibleResolvedLibraryCover(
        item = item,
        coverImageUrlProvider = coverImageUrlProvider,
        onCoverVisible = onCoverVisible,
        imageVariant = LibraryCoverImageVariant.GridLarge,
        modifier = Modifier.fillMaxSize().then(if (front) jacket.modifier else Modifier),
        showReadBadge = false,
    )
    if (front && touch.focused) {
        Box(Modifier.matchParentSize().border(FocusRing, LocalLoopColors.current.coverInk, AppCoverShape.shape))
    }
}

/** The places of the covers while the books are read from the device. */
@Composable
private fun QuietPile(metrics: LibraryFoldMetrics, modifier: Modifier = Modifier) {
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

/** Reaches out from the library's page under the status bar and a cutout beside it. */
@Composable
internal fun Modifier.underLibraryEdges(): Modifier {
    val edges = LocalLibraryEdges.current
    return layout { measurable, constraints ->
        val top = edges.calculateTopPadding().roundToPx()
        val left = edges.calculateLeftPadding(layoutDirection).roundToPx()
        val right = edges.calculateRightPadding(layoutDirection).roundToPx()
        val placeable = measurable.measure(Constraints.fixed(constraints.maxWidth + left + right, constraints.maxHeight + top))
        layout(constraints.maxWidth, constraints.maxHeight) { placeable.place(-left, -top) }
    }
}

/** Leaves out what the list covers: the colour is three gradients, and nobody sees them under the covers. */
@Composable
private fun Modifier.aboveTheList(fold: LibraryFoldState): Modifier {
    val statusBar = LocalLibraryEdges.current.calculateTopPadding()
    return drawWithContent {
        clipRect(bottom = (statusBar + LibraryFoldBar + LibraryListRadius).toPx() + fold.listTop) { this@drawWithContent.drawContent() }
    }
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
