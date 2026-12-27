package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.loopReadingGlass
import com.example.unifiedreader.ui.components.pileRamp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The books you are reading beside the list, on the window's back layer in the deep colour of the one in front. The
 * list slides over them until only a strip is left, with a small cover and how far it is read, or over all of it. Then
 * the books are only not seen: they keep their places for the covers that fly back, and the window keeps their colour.
 */
@Composable
internal fun LibraryPane(slide: LibrarySlide, metrics: LibraryPaneMetrics, content: LibraryPaneContent) {
    val there by animateFloatAsState(
        targetValue = if (content.setAside) SetAsideAlpha else 1f,
        animationSpec = AppMotion.effects(), label = "pane",
    )
    val touch = remember { LibraryPileTouch() }
    Box(Modifier.fillMaxSize()) {
        val tones = pileTones(content.reading.books, content.coverImageUrlProvider)
        val pile = content.reading.pile
        LendLibraryGround(pile, if (content.reading.isLoading) listOf(null) else tones, stays = content.host == null, content::coversWindow)
        // A list's page lies over the sheet of Lists, and comes out of its folder in its own colour.
        if (content.host != null || LocalAppBackLayer.current == null) {
            val ground = Modifier.fillMaxSize().libraryPushedGround { Offset(slide.edge.toPx(), 0f) }
            LibraryGround(pile, tones.known(), ground) {
                if (content.presence() < 1f) size else Size((slide.edge + LibraryListRadius).toPx(), size.height)
            }
        }
        // With nothing to read, the list lies over all of this for good: only the colour stays.
        if (content.host == null && content.reading.isEmpty && slide.cover.isThere) return@Box
        // As one picture: covers that fade one by one show through each other.
        Box(Modifier.width(metrics.width).fillMaxHeight().testTag(LibraryPaneTag).graphicsLayer {
            alpha = if (slide.hidesBooks) 0f else there * content.presence()
        }) {
            val books = Modifier.fillMaxSize().libraryPushedBooks { slide.edge.toPx() }
            val column = rememberScrollState()
            Box(Modifier.endsSoftlyAtRail().then(books).clearAndSetSemantics {}.graphicsLayer {
                alpha = pileAsColumn(slide.toStrip, column.value > 0)
                compositingStrategy = CompositingStrategy.ModulateAlpha
            }) { PaneBooks(slide, metrics, content, touch) }
            LibraryStripColumn(slide, content, column, books)
            if (!slide.cover.covers && !content.setAside) PaneTouches(slide, metrics, content, touch)
        }
    }
}

/** The outer covers fade out before the rail: they never lie behind its words. The layer ends there with the pane. */
private fun Modifier.endsSoftlyAtRail(): Modifier =
    graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }.drawWithCache {
        val fade = RailFade.toPx()
        val ltr = layoutDirection == LayoutDirection.Ltr
        val (from, to) = if (ltr) 0f to fade else size.width to size.width - fade
        val brush = Brush.horizontalGradient(0f to Color.Transparent, 1f to Color.Black, startX = from, endX = to)
        onDrawWithContent {
            drawContent()
            drawRect(brush, Offset(minOf(from, to), 0f), Size(fade, size.height), blendMode = BlendMode.DstIn)
        }
    }

@Composable
private fun BoxScope.PaneBooks(slide: LibrarySlide, metrics: LibraryPaneMetrics, content: LibraryPaneContent, touch: LibraryPileTouch) {
    val reading = content.reading
    val place = Modifier.padding(top = metrics.coverTop).fillMaxWidth().height(metrics.cover.height)
        .libraryFoldedCover(metrics, { slide.toStrip }, metrics::coverAt)
    when {
        reading.books.isNotEmpty() -> {
            PiledBooks(reading, metrics, touch, { slide.toStrip }, content.coverImageUrlProvider, content.onCoverVisible, place)
            PaneWords(slide, metrics) {
                reading.near().forEach { index ->
                    key(index) {
                        Column(
                            Modifier.sweptWith(reading.pile, index, PaneWordsTravel),
                            horizontalAlignment = Alignment.CenterHorizontally,
                        ) {
                            BookWords(reading.words[index], metrics, details = content.hasDetails(reading.books[index].item))
                            ContinueLabel(reading.words[index].action, Modifier.padding(top = ContinueGap).width(metrics.factsWidth))
                        }
                    }
                }
            }
        }
        reading.isLoading -> {
            QuietPile(metrics, place)
            PaneWords(slide, metrics) { QuietWords(metrics) }
        }
        // In the library the list goes over the pane then.
        content.host != null -> PaneWords(slide, metrics) { BareWords(metrics, content.invitation, title = reading.description) }
    }
}

/** The words leave early, to the side the list comes from. */
@Composable
private fun PaneWords(slide: LibrarySlide, metrics: LibraryPaneMetrics, content: @Composable BoxScope.() -> Unit) {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    Box(
        Modifier.fillMaxWidth().padding(top = metrics.wordsTop).graphicsLayer {
            alpha = 1f - pileRamp(slide.toStrip, WordsLeave, WordsGone)
            translationX = -toEnd * slide.toStrip * WordsAway.toPx()
            compositingStrategy = CompositingStrategy.ModulateAlpha
        },
        contentAlignment = Alignment.TopCenter,
        content = content,
    )
}

/** Looks like a button, and the touch of the whole book is under it. */
@Composable
private fun ContinueLabel(action: String, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Row(
        modifier.heightIn(min = ContinueHeight)
            .then(if (colors.highContrast) Modifier.border(1.dp, colors.coverInk, CircleShape) else Modifier.loopReadingGlass())
            .padding(horizontal = AppLayout.inset),
        horizontalArrangement = Arrangement.spacedBy(ContinueSpace),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(LoopIcons.Book, null, Modifier.size(ContinueIcon), tint = colors.coverInk)
        Text(
            action, Modifier.weight(1f), color = colors.coverInk, fontSize = 16.sp, fontWeight = FontWeight(740),
            letterSpacing = (-0.025).em, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        Icon(AppIcons.ArrowForward, null, Modifier.size(ContinueIcon), tint = colors.coverInk)
    }
}

@Composable
private fun BoxScope.PaneTouches(slide: LibrarySlide, metrics: LibraryPaneMetrics, content: LibraryPaneContent, touch: LibraryPileTouch) {
    val reading = content.reading
    if (slide.laid == LibraryWidth.Pane) {
        LibraryPileTouches(
            reading, metrics, touch, content.invitation, Modifier.fillMaxSize(), emptyTitle = reading.description,
            hasDetails = reading.front?.item?.let(content::hasDetails) == true,
        )
        content.command?.let {
            LibraryPileButton(
                it, wide = true,
                modifier = Modifier.align(Alignment.TopEnd).padding(top = PaneToolsTop, end = AppLayout.gridGap).graphicsLayer {
                    alpha = 1f - pileRamp(slide.toStrip, ToolsLeave, ToolsGone)
                    compositingStrategy = CompositingStrategy.ModulateAlpha
                },
            )
        }
    }
}

/**
 * The list's own ground beside the pane: round at its top corner on the pane's side, the shade it throws there, and
 * the handle for a finger. It goes on under the window's lower and end edges. Drawn once: the list is only pushed. Over
 * the books it throws no shade, like any other sheet. Over the rail its round corner goes out of the window, and the band
 * behind the clock takes the sheet's colour. The sheet's top stays below that band. The handle is as much there as [grip]
 * says: not at all while it doesn't answer.
 */
@Composable
internal fun Modifier.libraryListSheet(slide: LibrarySlide, grip: () -> Float): Modifier = libraryPushedList {
    val colors = LocalLoopColors.current
    val edges = LocalLibraryEdges.current
    drawWithCache {
        val wide = size.width + (if (layoutDirection == LayoutDirection.Ltr) edges.calculateRightPadding(layoutDirection)
            else edges.calculateLeftPadding(layoutDirection)).toPx()
        val tall = size.height + edges.calculateBottomPadding().toPx()
        val corner = CornerRadius(LibraryListRadius.toPx())
        val line = 1.dp.toPx()
        // The other corners lie outside the window: with four alike it is an outline Android can fill without a mask.
        val sheet = Size(wide + 3 * corner.x + slide.places.inset.toPx(), tall + 3 * corner.y)
        val clock = edges.calculateTopPadding().toPx()
        val reach = SheetShade.toPx()
        // It goes round the corner and is gone at the top: the colour runs on there, under the clock.
        val around = reach + corner.x
        val dark = Color.Black.copy(alpha = SheetShadeAlpha)
        val shade = Brush.horizontalGradient(listOf(Color.Transparent, dark), -reach, corner.x)
        val shadeAbove = Brush.radialGradient(listOf(dark, Color.Transparent), Offset(corner.x, around), around)
        val rim = Path().apply { addRoundRect(RoundRect(-line / 2, -line / 2, sheet.width, sheet.height, corner)) }
        val handle = Size(GripWidth.toPx(), GripHeight.toPx())
        val handleAt = Offset((AppLayout.inset.toPx() - handle.width) / 2, (size.height - handle.height) / 2)
        val ink = colors.onBackground
        onDrawBehind {
            // Beside the strip and further on it is all there. At the rail the sheet lies as those of the other screens.
            val beside = (slide.edge / slide.places.strip).coerceIn(0f, 1f)
            val out = slide.sheetCorner(this) - Offset(slide.edge.toPx(), 0f)
            scale(if (layoutDirection == LayoutDirection.Ltr) 1f else -1f, 1f) {
                if (!colors.highContrast) {
                    drawRect(shadeAbove, Offset(-reach, 0f), Size(around, around), alpha = beside)
                    drawRect(shade, Offset(-reach, around), Size(around, tall - around), alpha = beside)
                }
                translate(out.x, out.y) {
                    drawRoundRect(colors.background, size = sheet, cornerRadius = corner)
                    drawPath(rim, colors.hair, style = Stroke(line))
                }
                val fromStart = (slide.edge + slide.places.rail + slide.places.inset).toPx()
                drawRect(colors.background, Offset(-fromStart, -clock), Size(fromStart + wide, clock), alpha = slide.clockBand)
                drawRoundRect(ink, handleAt, handle, CornerRadius(handle.width / 2), alpha = GripAlpha * grip())
            }
        }
    }
}

internal const val LibraryPaneTag = "library-pane"
internal const val SetAsideAlpha = 0.38f

private val PaneWordsTravel = 130.dp
private val WordsAway = 90.dp
private const val WordsLeave = 0.03f
private const val WordsGone = 0.45f
private val ContinueGap = 22.dp
private val ContinueHeight = 54.dp
private val ContinueSpace = 10.dp
private val ContinueIcon = 20.dp

private val RailFade = 28.dp
private val PaneToolsTop = 14.dp
private const val ToolsLeave = 0.05f
private const val ToolsGone = 0.5f

private val SheetShade = 44.dp
private const val SheetShadeAlpha = 0.42f
private val GripWidth = 4.dp
private val GripHeight = 48.dp
private const val GripAlpha = 0.24f
