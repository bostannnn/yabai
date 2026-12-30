package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * Ratings: one rated title with its score and cover, or the average over how many titles got each half
 * star; and the finished ones still waiting for a rating, a tap away from it.
 */
@Composable
internal fun JournalRatingsPanel(
    overview: JournalPeriodOverview,
    covers: JournalCovers,
    onOpenItem: (JournalItemSummary) -> Unit,
    onOpenPage: (JournalSheetPage) -> Unit,
    modifier: Modifier = Modifier,
    stretch: Boolean = false,
) {
    val model = remember(overview) { overview.ratings() } ?: return
    JournalPanel(light = LoopLight.ratings, modifier = modifier) {
        JournalPanelTitle("Ratings") {
            if (model.count > 0) {
                JournalPanelLink("${model.count} rated", "See all ratings") { onOpenPage(JournalSheetPage.Ratings) }
            }
        }
        when {
            model.only != null -> OneRating(model.only, covers) { onOpenItem(model.only) }
            model.count > 1 -> ManyRatings(model, stretch) { onOpenPage(JournalSheetPage.Stacks) }
        }
        if (model.waiting.isNotEmpty()) {
            if (stretch && model.count <= 1) Spacer(Modifier.weight(1f))
            WaitingRow(model, covers) {
                model.waiting.singleOrNull()?.let(onOpenItem) ?: onOpenPage(JournalSheetPage.Finished(waitingOnly = true))
            }
        }
    }
}

@Composable
private fun OneRating(summary: JournalItemSummary, covers: JournalCovers, onOpen: () -> Unit) {
    val rating = summary.entry?.rating ?: return
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(UnifiedReaderThemeTokens.presentation.controlCornerRadius))
            .clickable(role = Role.Button, onClick = onOpen),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Row(Modifier.semantics(mergeDescendants = true) {}) {
                Text(
                    text = journalRatingValueLabel(rating), modifier = Modifier.alignByBaseline(),
                    style = journalFigureStyle(if (compact) 52.sp else 62.sp), color = LocalLoopColors.current.action,
                )
                Text(
                    text = " / 5", modifier = Modifier.alignByBaseline(),
                    style = MaterialTheme.typography.titleLarge, fontWeight = FontWeight.Bold,
                )
            }
            HalfStarMeter(rating, Modifier.padding(vertical = AppLayout.headingGap))
            Text(
                text = summary.item.displayTitle, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold,
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            JournalSourceLine(summary)
            summary.item.displaySubtitle?.let { author ->
                Text(
                    text = author, style = MaterialTheme.typography.bodyMedium, color = LocalLoopColors.current.muted,
                    maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
        }
        covers.Cover(summary, Modifier.width(if (compact) 88.dp else 104.dp))
    }
}

/** Ten blocks, one for each half star, warming from orange to yellow. */
@Composable
private fun HalfStarMeter(rating: Int, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Row(modifier.fillMaxWidth().clearAndSetSemantics {}, horizontalArrangement = Arrangement.spacedBy(MeterGap)) {
        for (half in 1..HalfStars) {
            val color = when {
                half > rating -> colors.onBackground.copy(alpha = EmptyAlpha)
                half <= WarmBlocks && !colors.highContrast -> LoopLight.ratingBar
                else -> colors.action
            }
            Box(Modifier.weight(1f).height(14.dp).background(color, RoundedCornerShape(MeterGap)))
        }
    }
}

@Composable
private fun ColumnScope.ManyRatings(model: JournalRatingsModel, stretch: Boolean, onOpen: () -> Unit) {
    val colors = LocalLoopColors.current
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(
            text = formatJournalAverage(model.average), modifier = Modifier.alignByBaseline(),
            style = journalFigureStyle(if (compact) 52.sp else 62.sp), color = colors.action,
        )
        Text(
            text = "★ Average", modifier = Modifier.alignByBaseline(),
            style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold,
        )
    }
    val most = model.halves.max()
    val chart = Modifier.fillMaxWidth()
        .then(if (stretch) Modifier.weight(1f).heightIn(min = HistogramHeight) else Modifier.height(HistogramHeight))
        .clip(RoundedCornerShape(UnifiedReaderThemeTokens.presentation.coverCornerRadius))
        .clickable(role = Role.Button, onClickLabel = "Titles by rating", onClick = onOpen)
        .semantics { contentDescription = model.spokenCounts() }
    Row(chart, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap), verticalAlignment = Alignment.Bottom) {
        model.halves.forEachIndexed { index, count ->
            HalfStarColumn(
                count = count, share = count.toFloat() / most, best = count == most, label = halfStarLabel(index + 1),
                modifier = Modifier.weight(1f).fillMaxHeight(),
            )
        }
    }
}

@Composable
private fun HalfStarColumn(count: Int, share: Float, best: Boolean, label: String, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    // High contrast marks the best one the way the hours do: blue among white.
    val bar = when {
        colors.highContrast -> if (best) colors.highlight else colors.action
        else -> if (best) colors.action else LoopLight.ratingBar
    }
    Column(modifier.clearAndSetSemantics {}, horizontalAlignment = Alignment.CenterHorizontally) {
        Column(
            Modifier.weight(1f).fillMaxWidth(),
            verticalArrangement = Arrangement.Bottom, horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            if (count > 0) {
                if (share < 1f) Spacer(Modifier.weight(1f - share))
                Text(
                    text = count.toString(), style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.ExtraBold,
                    color = if (best) bar else colors.onBackground,
                )
                // The number above the bar takes its own room, so the tallest bar still fits under it.
                Box(Modifier.fillMaxWidth().weight(share).background(bar))
            }
        }
        AppDivider(color = colors.onBackground.copy(alpha = BaselineAlpha))
        Text(
            text = label, modifier = Modifier.padding(top = AppLayout.headingGap / 2), maxLines = 1, softWrap = false,
            style = MaterialTheme.typography.labelSmall, color = if (count > 0) colors.onBackground else colors.muted,
        )
    }
}

@Composable
private fun WaitingRow(model: JournalRatingsModel, covers: JournalCovers, onOpen: () -> Unit) {
    val waiting = model.waiting
    val visible = waiting.take(WaitingCovers)
    val labels = LocalJournalSourceLabels.current.rows
    val labelled = visible.any { it.item.itemId in labels }
    Column {
        AppDivider(Modifier.padding(top = AppLayout.gridGap))
        Row(
            modifier = Modifier.fillMaxWidth().clickable(role = Role.Button, onClick = onOpen).padding(top = AppLayout.gridGap),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (!labelled) {
                Row(horizontalArrangement = Arrangement.spacedBy(-WaitingOverlap)) {
                    visible.forEach { covers.Cover(it, Modifier.width(WaitingCover)) }
                }
            }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                if (labelled) WaitingCoversWithLabels(visible, covers)
                Text(
                    text = waiting.singleOrNull()?.let { "Rate ${it.daysTitle()}" } ?: "${waiting.size} waiting for a rating",
                    style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold,
                    maxLines = 2, overflow = TextOverflow.Ellipsis,
                )
            }
            Icon(AppIcons.KeyboardArrowRight, contentDescription = null, modifier = Modifier.size(20.dp))
        }
    }
}

@Composable
private fun WaitingCoversWithLabels(books: List<JournalItemSummary>, covers: JournalCovers) {
    Row(
        Modifier.horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        books.forEach { book ->
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                covers.Cover(book, Modifier.width(WaitingCover))
                JournalSourceLine(book)
            }
        }
    }
}

private const val WarmBlocks = 6
private const val WaitingCovers = 3
private const val EmptyAlpha = 0.18f
private const val BaselineAlpha = 0.4f
private val MeterGap = 3.dp
private val HistogramHeight = 124.dp
private val WaitingCover = 32.dp
private val WaitingOverlap = 14.dp
