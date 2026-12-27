package com.example.unifiedreader.feature.library

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImagePainter
import coil.compose.rememberAsyncImagePainter
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * A series tile's stack: the edges of two more covers behind the first, raised above its top
 * (into the grid's row gap, so the tile keeps the grid's cover size) and inset from its sides.
 */
@Composable
internal fun Modifier.librarySeriesStack(): Modifier {
    val near = MaterialTheme.colorScheme.surfaceContainerHigh
    val far = MaterialTheme.colorScheme.surfaceContainerHighest
    val edge = MaterialTheme.colorScheme.outlineVariant
    val radius = UnifiedReaderThemeTokens.presentation.coverCornerRadius
    return drawBehind {
        drawStackEdge(inset = 14.dp, raise = LibrarySeriesStackRaise, fill = far, edge = edge, radius = radius)
        drawStackEdge(inset = 7.dp, raise = 6.dp, fill = near, edge = edge, radius = radius)
    }
}

/** How far a series tile's stack shows above its cover, into the gap over its row. */
internal val LibrarySeriesStackRaise = 12.dp

private fun DrawScope.drawStackEdge(
    inset: Dp,
    raise: Dp,
    fill: Color,
    edge: Color,
    radius: Dp,
) {
    val left = inset.toPx()
    val top = -raise.toPx()
    // The strip runs down behind the cover; only its raised part shows.
    val size = Size(size.width - 2 * left, raise.toPx() + 2 * radius.toPx())
    val corner = CornerRadius(radius.toPx())
    drawRoundRect(color = fill, topLeft = Offset(left, top), size = size, cornerRadius = corner)
    drawRoundRect(color = edge, topLeft = Offset(left, top), size = size, cornerRadius = corner, style = Stroke(width = 1.dp.toPx()))
}

/**
 * What a tile's picture may stay for while another one loads. The first stack arrives over the series' own cover, and
 * that one stays until the issue's cover is there. Another issue in front starts anew.
 */
internal class LibraryJacketIdentity(private val rootId: String) {
    private var first: String? = null

    fun of(frontId: String?): String {
        if (first == null) first = frontId
        return if (frontId == null || frontId == first) rootId else frontId
    }
}

private val UnderCoverVariant = LibraryCoverImageVariant.ShelfPreview

@Composable
internal fun LibrarySeriesStack.frontCoverUrl(
    root: ReadableItem,
    variant: LibraryCoverImageVariant,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
): String? {
    val visible by rememberUpdatedState(onCoverVisible)
    val generation = LocalLibraryCoverGeneration.current
    LaunchedEffect(this, variant, generation) {
        visible(front, variant)
        behind.forEach { visible(it, UnderCoverVariant) }
    }
    // A refresh can briefly lose the same issue's URL.
    var previous by remember(root.id, front.id, generation) { mutableStateOf<String?>(null) }
    val url = coverImageUrlProvider(front, variant)?.takeIf(String::isNotBlank)
    if (url != null) SideEffect { previous = url }
    return url ?: previous
}

@Composable
internal fun LibrarySeriesStack.issuePainters(
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
): List<Painter?> = behind.map { issue ->
    key(issue.id) {
        val url = coverImageUrlProvider(issue, UnderCoverVariant)?.takeIf(String::isNotBlank)
        if (url == null) {
            null
        } else {
            val request = rememberLibraryCoverImageRequest(LocalContext.current, url, UnderCoverVariant)
            val painter = rememberAsyncImagePainter(request)
            (painter.state as? AsyncImagePainter.State.Success)?.painter
        }
    }
}
