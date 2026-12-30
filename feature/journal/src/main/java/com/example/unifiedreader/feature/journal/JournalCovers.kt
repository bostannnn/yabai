package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/** Draws a title's cover as the library resolves it, at the width it is given. */
@Stable
internal class JournalCovers(
    private val imageUrl: (ReadableItem, LibraryCoverImageVariant) -> String?,
    private val onVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
) {
    @Composable
    fun Cover(summary: JournalItemSummary, modifier: Modifier = Modifier) {
        JournalCoverArt(
            item = summary.item,
            catalogItem = summary.catalogItem,
            coverImageUrlProvider = imageUrl,
            onCoverVisible = onVisible,
            modifier = modifier
                .aspectRatio(CoverAspect)
                .clip(RoundedCornerShape(UnifiedReaderThemeTokens.presentation.coverCornerRadius)),
        )
    }
}

/** A cover with its title, its author and what the panel says about it. */
@Composable
internal fun CoverTile(
    summary: JournalItemSummary,
    covers: JournalCovers,
    onOpen: () -> Unit,
    modifier: Modifier = Modifier,
    details: @Composable () -> Unit,
) {
    Column(
        modifier
            .clip(RoundedCornerShape(UnifiedReaderThemeTokens.presentation.coverCornerRadius))
            .clickable(role = Role.Button, onClick = onOpen),
    ) {
        covers.Cover(summary, Modifier.fillMaxWidth())
        Text(
            text = summary.item.displayTitle, modifier = Modifier.padding(top = AppLayout.headingGap),
            style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        Text(
            text = summary.item.displaySubtitle.orEmpty(), style = MaterialTheme.typography.labelMedium,
            color = LocalLoopColors.current.muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        JournalSourceLine(summary)
        details()
    }
}

@Composable
internal fun CoverPlaceholder(modifier: Modifier = Modifier) {
    val color = LocalLoopColors.current.onBackground.copy(alpha = CoverQuietAlpha)
    val shape = RoundedCornerShape(UnifiedReaderThemeTokens.presentation.coverCornerRadius)
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Box(Modifier.fillMaxWidth().aspectRatio(CoverAspect).background(color, shape))
        Text(text = "", style = MaterialTheme.typography.titleSmall, modifier = Modifier.fillMaxWidth().background(color, shape))
        Text(text = "", style = MaterialTheme.typography.labelMedium, modifier = Modifier.fillMaxWidth(HalfWidth).background(color, shape))
    }
}

/**
 * Covers side by side: as many as fit the panel evenly from a tablet up, and a row that scrolls on phones,
 * where the next cover shows at the edge. Plain rows, so a panel can be asked how tall it is.
 */
@Composable
internal fun <T> CoverRow(
    innerWidth: Dp,
    items: List<T>,
    modifier: Modifier = Modifier,
    tile: @Composable (index: Int, item: T, modifier: Modifier) -> Unit,
) {
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    val columns = if (compact) ScrolledCovers else journalCoverColumns(innerWidth)
    val across = if (compact) {
        Modifier.toPanelEdges().horizontalScroll(rememberScrollState()).padding(horizontal = AppLayout.inset)
    } else {
        Modifier.fillMaxWidth()
    }
    Row(modifier.padding(top = AppLayout.gridGap).then(across), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        items.take(columns).forEachIndexed { index, item ->
            key(index) { tile(index, item, if (compact) Modifier.width(PhoneCover) else Modifier.weight(1f)) }
        }
        if (!compact) repeat(columns - items.size) { Spacer(Modifier.weight(1f)) }
    }
}

/** As wide as the whole panel, past its padding, so a row slides out from under the panel's edge. */
private fun Modifier.toPanelEdges(): Modifier = layout { measurable, constraints ->
    val inset = AppLayout.inset.roundToPx()
    val placeable = measurable.measure(constraints.copy(minWidth = 0, maxWidth = constraints.maxWidth + inset * 2))
    layout(constraints.maxWidth, placeable.height) { placeable.place(-inset, 0) }
}

/** How many covers fit across a panel's [width] without getting smaller than a phone's. */
internal fun journalCoverColumns(width: Dp): Int =
    ((width + AppLayout.gridGap) / (PhoneCover + AppLayout.gridGap)).toInt().coerceIn(2, ScrolledCovers)

private val PhoneCover = 116.dp
private const val ScrolledCovers = 12
private const val CoverAspect = 2f / 3f
private const val HalfWidth = 0.6f

/** What a cover's place and a line's track have of the text's colour. */
internal const val CoverQuietAlpha = 0.16f
