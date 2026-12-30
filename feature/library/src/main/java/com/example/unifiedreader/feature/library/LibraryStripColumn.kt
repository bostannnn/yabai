package com.example.unifiedreader.feature.library

import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.appPressScale
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.pileRamp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The books of the pile as one column of small covers, the front one first, for the list beside them. The front cover of
 * the pile gets small on its way here, and the column has it from there on. Only nearby rows need covers.
 * Until it is seen it takes no touch, and TalkBack doesn't read it.
 */
@Composable
internal fun LibraryStripColumn(slide: LibrarySlide, content: LibraryPaneContent, scroll: LazyListState, modifier: Modifier = Modifier) {
    val reading = content.reading
    val rests = slide.laid == LibraryWidth.Strip
    val seen by remember(slide) { derivedStateOf { !slide.hidesBooks && slide.toStrip > ColumnComes } }
    if (reading.books.isEmpty() || !seen) return
    val front = reading.pile.settled
    val order = remember(front, reading.books.size) { stripOrder(front, reading.books.size) }
    val used = rests && !slide.cover.covers && !content.setAside
    val foot = LocalLibraryEdges.current.calculateBottomPadding()
    Box(modifier.then(if (used) Modifier else Modifier.clearAndSetSemantics {})) {
        LazyColumn(
            Modifier.width(LibraryStrip).fillMaxHeight().testTag(LibraryStripTag)
                .graphicsLayer {
                    alpha = pileRamp(slide.toStrip, ColumnComes, ColumnThere)
                    compositingStrategy = CompositingStrategy.Offscreen
                }
                .fadesWhereItGoesOn(scroll, foot),
            state = scroll,
            userScrollEnabled = used,
            contentPadding = PaddingValues(top = StripCoverTop, bottom = StripCoverTop + foot),
            verticalArrangement = Arrangement.spacedBy(BookGap),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            // Keep the scroll offset when a newly chosen cover takes the first slot.
            items(order) { index ->
                key(reading.books[index].item.id) {
                    val comes = { from: Float ->
                        if (index != front || scroll.canScrollBackward) 1f else pileRamp(slide.toStrip, from, 1f)
                    }
                    StripBook(reading, index, content, used, cover = { if (comes(0f) >= 1f) 1f else 0f }, words = { comes(FrontWords) })
                }
            }
        }
    }
}

@Composable
private fun StripBook(
    reading: LibraryPiledBooks,
    index: Int,
    content: LibraryPaneContent,
    enabled: Boolean,
    cover: () -> Float,
    words: () -> Float,
) {
    val colors = LocalLoopColors.current
    val book = reading.books[index]
    val says = reading.words[index]
    val front = index == reading.pile.settled
    val jacket = rememberBookJacket(book.item.id, "strip")
    val details = rememberBookDetails(jacket) { reading.showDetails(book) }
    val touches = remember { MutableInteractionSource() }
    Column(
        Modifier.fillMaxWidth()
            .combinedClickable(
                interactionSource = touches, indication = null, enabled = enabled, role = Role.Button,
                onLongClickLabel = "Details", onLongClick = details,
            ) { reading.read(book) }
            .semantics(mergeDescendants = true) { contentDescription = "${says.action}: ${says.spoken}" }
            .appPressScale(touches),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(WordsGap),
    ) {
        VisibleResolvedLibraryCover(
            item = book.item,
            coverImageUrlProvider = content.coverImageUrlProvider,
            onCoverVisible = content.onCoverVisible,
            imageVariant = LibraryCoverImageVariant.ShelfRow,
            modifier = Modifier.size(StripCover).then(if (front) Modifier.outlined(colors.coverInk, words) else Modifier)
                .graphicsLayer { alpha = cover() }.then(jacket.modifier),
            showReadBadge = false,
        )
        Text(
            says.facts.firstOrNull().orEmpty(), Modifier.clearAndSetSemantics {}.graphicsLayer { alpha = words() },
            color = colors.coverInk, fontSize = 12.sp, lineHeight = 14.sp,
            fontWeight = FontWeight(780), letterSpacing = (-0.02).em, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        PileProgress(says, Modifier.graphicsLayer { alpha = words() }.width(StripCover.width).height(LineHeight))
    }
}

/** Every book once, the one in [front] first and the others in the pile's order. */
internal fun stripOrder(front: Int, count: Int): List<Int> = (0 until count).sortedByDescending { it == front }

/** How much of the pile is seen on its way to the column. With the column [scrolled] its front book lies elsewhere, so they change over. */
internal fun pileAsColumn(toStrip: Float, scrolled: Boolean): Float = when {
    toStrip >= 1f -> 0f
    scrolled -> 1f - pileRamp(toStrip, ColumnComes, ColumnThere)
    else -> 1f
}

/** A line around the cover, a little away from it. */
private fun Modifier.outlined(ink: Color, alpha: () -> Float): Modifier = drawBehind {
    val line = OutlineWidth.toPx()
    val out = OutlineGap.toPx() + line / 2
    val corner = CornerRadius(AppCoverShape.edgeCorner.toPx() + out)
    drawRoundRect(ink, Offset(-out, -out), Size(size.width + out * 2, size.height + out * 2), corner, Stroke(line), alpha())
}

/** Above the system's bar, which is [below]. */
private fun Modifier.fadesWhereItGoesOn(scroll: LazyListState, below: Dp): Modifier = drawWithContent {
    drawContent()
    val top = StripCoverTop.toPx()
    val foot = FadeHeight.toPx()
    if (scroll.canScrollBackward) {
        // It comes as far as the column has gone, or it would jump.
        val seen = if (scroll.firstVisibleItemIndex > 0) 0f else 1f - (scroll.firstVisibleItemScrollOffset / top).coerceAtMost(1f)
        val brush = Brush.verticalGradient(listOf(Color.Black.copy(alpha = seen), Color.Black), 0f, top)
        drawRect(brush, size = Size(size.width, top), blendMode = BlendMode.DstIn)
    }
    if (scroll.canScrollForward) {
        val info = scroll.layoutInfo
        val last = info.visibleItemsInfo.lastOrNull()
        val left = if (last != null && last.index == info.totalItemsCount - 1) {
            (last.offset + last.size + info.afterContentPadding - info.viewportEndOffset).coerceAtLeast(0).toFloat()
        } else foot
        val seen = 1f - (left / foot).coerceIn(0f, 1f)
        val end = size.height - below.toPx()
        val from = end - foot
        val brush = Brush.verticalGradient(listOf(Color.Black, Color.Black.copy(alpha = seen)), from, end)
        drawRect(brush, Offset(0f, from), Size(size.width, size.height - from), blendMode = BlendMode.DstIn)
    }
}

internal const val LibraryStripTag = "library-strip"
private const val ColumnComes = 0.72f
private const val ColumnThere = 0.98f
private const val FrontWords = 0.92f
private val BookGap = 14.dp
private val WordsGap = 6.dp
private val LineHeight = 3.dp
private val FadeHeight = 46.dp
private val OutlineWidth = 2.dp
private val OutlineGap = 3.dp
