package com.example.unifiedreader.feature.library

import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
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
import com.example.unifiedreader.ui.components.loopReadingGlass
import com.example.unifiedreader.ui.components.pileRamp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first

/**
 * The books of the pile as one column of small covers, the front one first, for the list beside them. The front cover of
 * the pile gets small on its way here, and the column has it from there on. Nothing is composed while it scrolls.
 * Until it is seen it takes no touch, and TalkBack doesn't read it.
 */
@Composable
internal fun LibraryStripColumn(slide: LibrarySlide, content: LibraryPaneContent, scroll: ScrollState, modifier: Modifier = Modifier) {
    val reading = content.reading
    val rests = slide.laid == LibraryWidth.Strip
    val seen by remember(slide) { derivedStateOf { slide.toStrip > ColumnComes } }
    // Beside the open pane nobody sees them: they wait until the page is there, and are ready before a finger comes.
    // Under a list that lies over all the books they wait until it goes back.
    var ready by remember { mutableStateOf(rests) }
    LaunchedEffect(slide) {
        snapshotFlow { slide.hidesBooks }.first { hidden -> !hidden }
        if (slide.toStrip == 0f) delay(ReadyAfter)
        ready = true
    }
    if (reading.books.isEmpty() || !(ready || rests)) return
    val used = rests && seen && !slide.cover.covers && !content.setAside
    val foot = LocalLibraryEdges.current.calculateBottomPadding()
    Box(modifier.then(if (used) Modifier else Modifier.clearAndSetSemantics {})) {
        Column(
            Modifier.width(LibraryStrip).fillMaxHeight().testTag(LibraryStripTag)
                .graphicsLayer {
                    alpha = pileRamp(slide.toStrip, ColumnComes, ColumnThere)
                    compositingStrategy = CompositingStrategy.Offscreen
                }
                .fadesWhereItGoesOn(scroll, foot)
                .verticalScroll(scroll, enabled = used)
                .padding(top = StripCoverTop, bottom = StripCoverTop + foot),
            verticalArrangement = Arrangement.spacedBy(BookGap),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            stripOrder(reading.pile.settled, reading.books.size).forEach { index ->
                key(reading.books[index].item.id) {
                    // The pile's own cover comes there: until then its place is empty, and has no line around it.
                    val comes = { from: Float ->
                        if (index != reading.pile.settled || scroll.value > 0) 1f else pileRamp(slide.toStrip, from, 1f)
                    }
                    StripBook(reading, index, content, used, cover = { if (comes(0f) >= 1f) 1f else 0f }, words = { comes(FrontWords) })
                }
            }
            content.command?.takeIf { it.count > reading.inProgress }?.let { StripMore(it, it.count - reading.inProgress, used) }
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
    val details = rememberBookDetails(jacket) { reading.showDetails(book) }.takeIf { content.hasDetails(book.item) }
    val touches = remember { MutableInteractionSource() }
    Column(
        Modifier.fillMaxWidth()
            .combinedClickable(
                interactionSource = touches, indication = null, enabled = enabled, role = Role.Button,
                onLongClickLabel = details?.let { "Details" }, onLongClick = details,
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

/** The books in progress that have no place in the column: all of them are in the list then. */
@Composable
private fun StripMore(command: LibraryPileCommand, count: Int, enabled: Boolean) {
    val colors = LocalLoopColors.current
    val touches = remember { MutableInteractionSource() }
    Box(
        Modifier.width(StripCover.width).height(MoreHeight)
            .clickable(touches, indication = null, enabled = enabled, role = Role.Button) { command.press?.invoke() }
            .semantics { contentDescription = "Show all, ${command.label}" }
            .appPressScale(touches)
            .then(if (colors.highContrast) Modifier.border(1.dp, colors.coverInk, CircleShape) else Modifier.loopReadingGlass()),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            "+$count", Modifier.clearAndSetSemantics {}, color = colors.coverInk,
            fontSize = 15.sp, fontWeight = FontWeight(780), maxLines = 1,
        )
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
private fun Modifier.fadesWhereItGoesOn(scroll: ScrollState, below: Dp): Modifier = drawWithContent {
    drawContent()
    val top = StripCoverTop.toPx()
    val foot = FadeHeight.toPx()
    if (scroll.value > 0) {
        // It comes as far as the column has gone, or it would jump.
        val seen = 1f - (scroll.value / top).coerceIn(0f, 1f)
        val brush = Brush.verticalGradient(listOf(Color.Black.copy(alpha = seen), Color.Black), 0f, top)
        drawRect(brush, size = Size(size.width, top), blendMode = BlendMode.DstIn)
    }
    val left = scroll.maxValue - scroll.value
    if (left > 0) {
        val seen = 1f - (left / foot).coerceIn(0f, 1f)
        val end = size.height - below.toPx()
        val from = end - foot
        val brush = Brush.verticalGradient(listOf(Color.Black, Color.Black.copy(alpha = seen)), from, end)
        drawRect(brush, Offset(0f, from), Size(size.width, size.height - from), blendMode = BlendMode.DstIn)
    }
}

internal const val LibraryStripTag = "library-strip"
private const val ReadyAfter = 600L
private const val ColumnComes = 0.72f
private const val ColumnThere = 0.98f
private const val FrontWords = 0.92f
private val BookGap = 14.dp
private val WordsGap = 6.dp
private val LineHeight = 3.dp
private val MoreHeight = 40.dp
private val FadeHeight = 46.dp
private val OutlineWidth = 2.dp
private val OutlineGap = 3.dp
