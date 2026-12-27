package com.example.unifiedreader.ui.components

import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.requiredSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionOnScreen
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextMotion
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.sp
import kotlin.math.roundToInt

/** The reader keeps its slot, including its Android views, across both ends of the film. */
@Composable
fun AppBookFilmStage(
    film: AppBookFilm?,
    cover: @Composable (Modifier) -> Unit,
    title: String,
    author: String?,
    modifier: Modifier = Modifier,
    pages: Int = 1,
    onFirstPage: Boolean = false,
    book: AppBookFilmBook? = film?.book,
    onReopen: () -> Unit = {},
    reader: @Composable () -> Unit,
) {
    val active = film?.takeIf { it.isRunning }
    SideEffect { film?.readerOnFirstPage = onFirstPage }
    var offset by remember { mutableStateOf(Offset.Zero) }
    val reopen by rememberUpdatedState(onReopen)
    val stage = when {
        film?.landed == true -> Modifier.drawWithContent {}
        active == null -> Modifier
        else -> Modifier.onGloballyPositioned { offset = it.positionOnScreen() }.filmOpacity(active)
    }
    BoxWithConstraints(modifier.fillMaxSize().then(stage)) {
        val screen = Size(constraints.maxWidth.toFloat(), constraints.maxHeight.toFloat())
        val drawing = if (active != null && book != null && !screen.isEmpty()) {
            rememberBookDrawing(screen, book, title, author, pages)
        } else null
        val projection = if (drawing == null || active == null) Modifier else {
            Modifier.clearAndSetSemantics {}
                .drawWithContent { drawing.draw(this, active, offset) }
                .graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }
        }
        Box(Modifier.fillMaxSize().then(projection)) { reader() }
        if (drawing != null && active != null) {
            val size = with(LocalDensity.current) { drawing.geometry.held.size.toDpSize() }
            Box(
                Modifier.matchParentSize().clearAndSetSemantics {}.pointerInput(active, drawing) {
                    detectTapGestures { tap -> if (drawing.isCaught(tap, active, offset)) reopen() }
                },
                contentAlignment = AbsoluteAlignment.TopLeft,
            ) {
                cover(
                    Modifier.requiredSize(size).drawWithContent { drawing.front(this, active, offset) }
                        .graphicsLayer { alpha = active.artAlpha() },
                )
            }
        }
    }
}

/** The larger picture comes in over the cover as it was on the shelf. */
private fun AppBookFilm.artAlpha(): Float = if (hasPicture) bookRamp(progress, ArtStart, ArtEnd) else 1f

private fun Modifier.filmOpacity(film: AppBookFilm) = drawWithContent {
    val opacity = film.opacity
    val canvas = drawContext.canvas.nativeCanvas
    if (opacity < 1f) canvas.saveLayerAlpha(0f, 0f, size.width, size.height, (opacity * Opaque).toInt())
    drawContent()
    if (opacity < 1f) canvas.restore()
}

@Composable
private fun rememberBookDrawing(
    screen: Size,
    book: AppBookFilmBook,
    title: String,
    author: String?,
    pages: Int,
): BookFilmDrawing {
    val density = LocalDensity.current
    val measurer = rememberTextMeasurer()
    val geometry = remember(screen, density, book.thin, book.rightToLeft, pages) {
        BookGeometry(screen, density.density, book.thin, book.rightToLeft, pages == 2)
    }
    val width = (geometry.held.width * PrintWidth).roundToInt()
    val heading = remember(measurer, book.paper, title, width, book.thin) {
        if (book.thin) null else measurer.print(title, width, book, true)
    }
    val byline = remember(measurer, book.paper, author, width, book.thin) {
        if (book.thin || author.isNullOrBlank()) null else measurer.print(author, width, book, false)
    }
    return remember(geometry, book, heading, byline) { BookFilmDrawing(geometry, book, heading, byline) }
}

private fun TextMeasurer.print(text: String, width: Int, book: AppBookFilmBook, heading: Boolean): TextLayoutResult =
    measure(
        text = text,
        style = AppBookType.title(text).copy(
            color = book.paper.text,
            fontSize = if (heading) Heading else Byline,
            lineHeight = if (heading) HeadingLine else BylineLine,
            textAlign = TextAlign.Center,
            textMotion = TextMotion.Animated,
        ),
        constraints = Constraints.fixedWidth(width),
        maxLines = if (heading) HeadingLines else 2,
        overflow = TextOverflow.Ellipsis,
    )

private const val PrintWidth = 0.82f
private const val ArtStart = 0.04f
private const val ArtEnd = 0.16f
private const val Opaque = 255
private val Heading = 22.sp
private val HeadingLine = 26.sp
private val Byline = 14.sp
private val BylineLine = 18.sp
private const val HeadingLines = 4
