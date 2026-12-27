package com.example.unifiedreader.ui.components

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Immutable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.geometry.isSpecified
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.addOutline
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LoopType

/**
 * The book face: a title, a book's or a comic's, is set in it under a cover, in a row, on the reading card
 * and on its own page, so the title reads as the book's and everything around it as the app's. It never
 * takes the tight spacing of the app's face: at small sizes the serif's letters would touch.
 */
object AppBookType {
    /** Loop's serif has no Cyrillic; such a title takes the device's serif whole instead of dropping to a sans. */
    private fun family(title: String): FontFamily =
        if (title.any { it in CyrillicLetters }) FontFamily.Serif else LoopType.book

    /** [style]'s size and colour for [title], in the book face. */
    fun title(title: String, style: TextStyle = LoopType.title): TextStyle = style.copy(
        fontFamily = family(title),
        fontWeight = LoopType.title.fontWeight,
        letterSpacing = LoopType.title.letterSpacing,
    )

    private val CyrillicLetters = '\u0400'..'\u052F'
}

/** How far each issue under a comic series' cover shows, [aside] toward the end and [down]. The cover gives up twice that. */
@Immutable
class ComicPileStep private constructor(val aside: Dp, val down: Dp) {
    companion object {
        val Close = ComicPileStep(4.dp, 4.dp)

        /** From Large covers on, where the pictures below are big enough to know. */
        val Wide = ComicPileStep(7.dp, 10.dp)
    }
}

/**
 * A cover as a bound book: 2 on the spine side and 5 on the fore-edge, a soft shadow under it and its spine
 * edge shaded. Covers are the one piece of content that is not flat on the ground. A comic is a stapled
 * issue, not a bound book: [comicShape] (2 on every corner), the same shadow, no spine; a comic series
 * lies as a pile of its issues ([comicPile]).
 */
object AppCoverShape {
    val spineCorner: Dp = 2.dp
    val edgeCorner: Dp = 5.dp
    val elevation: Dp = 6.dp

    val shape: Shape = RoundedCornerShape(
        topStart = spineCorner,
        bottomStart = spineCorner,
        topEnd = edgeCorner,
        bottomEnd = edgeCorner,
    )

    val comicCorner: Dp = 2.dp
    val comicShape: Shape = RoundedCornerShape(comicCorner)

    /** What the cover gives up at its end and bottom for the pile: two issues show under it. */
    val pileDepth: Dp = ComicPileStep.Close.aside * 2

    // How much darker the near issue is, then the far one: the cover's own art, and a cover of its own.
    private val pileShades = floatArrayOf(0.35f, 0.55f)
    private val issueShades = floatArrayOf(0.20f, 0.40f)
    private val pileEdge: Dp = 1.dp

    /**
     * The issues under a comic series' cover: what this draws (the cover, already smaller than its slot by twice
     * [step]) twice more behind itself, a [step] and two away, darkened, each outlined in [gap] (the ground) so the
     * issues read apart. Put it before the cover's shadow and clip.
     *
     * [issues] are the real covers of the next two, the nearer one first. One that isn't there yet, or doesn't
     * exist, looks as without them, on the same place: nothing jumps when the picture arrives. Take [step] by the
     * size of the cover, never by whether there are pictures.
     */
    fun Modifier.comicPile(
        gap: Color,
        step: ComicPileStep = ComicPileStep.Close,
        issues: List<Painter?> = emptyList(),
        towardStart: Boolean = false,
    ): Modifier = drawWithContent {
        val outline = comicShape.createOutline(size, layoutDirection, this)
        val side = pileSide(layoutDirection, towardStart)
        val edge = Stroke(width = pileEdge.toPx())
        for (under in pileShades.indices.reversed()) {
            val issue = issues.getOrNull(under)
            translate(left = step.aside.toPx() * (under + 1) * side, top = step.down.toPx() * (under + 1)) {
                // The shadow comes with the cover's own art, so it is drawn under a real cover too.
                this@drawWithContent.drawContent()
                if (issue != null) clipPath(Path().apply { addOutline(outline) }) { drawCropped(issue) }
                drawOutline(outline, Color.Black.copy(alpha = if (issue != null) issueShades[under] else pileShades[under]))
                drawOutline(outline, gap, style = edge)
            }
        }
        drawContent()
    }

    internal fun pileSide(direction: LayoutDirection, towardStart: Boolean): Float =
        if ((direction == LayoutDirection.Ltr) == towardStart) -1f else 1f

    // Fills the cover from its middle, as the covers' own images do.
    private fun DrawScope.drawCropped(image: Painter) {
        val own = image.intrinsicSize.takeIf { it.isSpecified && !it.isEmpty() } ?: size
        val scale = maxOf(size.width / own.width, size.height / own.height)
        val drawn = Size(own.width * scale, own.height * scale)
        translate((size.width - drawn.width) / 2, (size.height - drawn.height) / 2) { with(image) { draw(drawn) } }
    }

    // A dark line at the spine, a thin light one beside it, then nothing within the first 9% of the width.
    private const val SpineReach = 0.09f
    private val spineStops = arrayOf(
        0f to Color.Black.copy(alpha = 0.22f),
        0.28f to Color.White.copy(alpha = 0.08f),
        0.67f to Color.Black.copy(alpha = 0.06f),
        1f to Color.Transparent,
    )

    /** The spine's shading, drawn over the cover's art. */
    fun Modifier.coverSpine(): Modifier = drawWithContent {
        drawContent()
        val reach = size.width * SpineReach
        if (reach > 0f) {
            drawRect(
                brush = Brush.horizontalGradient(colorStops = spineStops, startX = 0f, endX = reach),
                size = size.copy(width = reach),
            )
        }
    }
}
