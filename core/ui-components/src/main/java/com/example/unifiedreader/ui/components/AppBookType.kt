package com.example.unifiedreader.ui.components

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawOutline
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.translate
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

    /** How far each issue under a comic series' cover shows, down and toward the end. */
    val pileStep: Dp = 4.dp

    /** What the cover gives up at its end and bottom for the pile: two issues show under it. */
    val pileDepth: Dp = pileStep * 2

    // The far issue, then the near one: the cover's own art this much darker.
    private val pileShades = floatArrayOf(0.55f, 0.35f)
    private val pileEdge: Dp = 1.dp

    /**
     * The issues under a comic series' cover: what this draws (the cover, already [pileDepth] smaller than
     * its slot) twice more behind itself, [pileStep] and twice that down and toward the end, darkened, each
     * outlined in [gap] (the ground) so the issues read apart. Put it before the cover's shadow and clip.
     */
    fun Modifier.comicPile(gap: Color): Modifier = drawWithContent {
        val outline = comicShape.createOutline(size, layoutDirection, this)
        val toEnd = if (layoutDirection == LayoutDirection.Ltr) 1f else -1f
        val step = pileStep.toPx()
        val edge = Stroke(width = pileEdge.toPx())
        pileShades.forEachIndexed { index, shade ->
            val offset = step * (pileShades.size - index)
            translate(left = offset * toEnd, top = offset) {
                this@drawWithContent.drawContent()
                drawOutline(outline, Color.Black.copy(alpha = shade))
                drawOutline(outline, gap, style = edge)
            }
        }
        drawContent()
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
