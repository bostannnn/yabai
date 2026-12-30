package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalAppCardCovered
import com.example.unifiedreader.ui.components.appSkeletonPulse
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * What you read: the books and comics given time in the period, longest first, each under its cover with a
 * line against the longest, its time and its days. The rest, and the ones only opened for a moment, are
 * behind See all. While the journal's books are still [loading], blank covers hold the panel's place.
 */
@Composable
internal fun JournalWhatYouReadPanel(
    overview: JournalPeriodOverview,
    loading: Boolean,
    covers: JournalCovers,
    innerWidth: Dp,
    onOpenItem: (JournalItemSummary) -> Unit,
    onSeeAll: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val reading = remember(overview) { overview.whatYouRead() }
    if (!loading && reading.read.isEmpty() && reading.opened.isEmpty()) return
    val longest = reading.read.maxOfOrNull(JournalReadItem::readingMillis) ?: 0L
    // Nothing read for longer than a moment: the opened ones are what there is.
    val titles = reading.read.ifEmpty { reading.opened }
    JournalPanel(light = LoopLight.books, modifier = modifier) {
        JournalPanelTitle("What you read", count = titles.size.takeUnless { loading }) {
            if (!loading) JournalPanelLink("See all", "See all What you read", onSeeAll)
        }
        if (loading) {
            JournalLoadingCovers(innerWidth)
            return@JournalPanel
        }
        CoverRow(innerWidth, titles) { index, item, tile ->
            val color = LoopLight.bookLines[index % LoopLight.bookLines.size].takeUnless { LocalLoopColors.current.highContrast }
                ?: LocalLoopColors.current.action
            CoverTile(item.summary, covers, onOpen = { onOpenItem(item.summary) }, modifier = tile) {
                ReadLine(item, longest, color)
            }
        }
    }
}

/** The line against the longest title, the time (or the pages read elsewhere), and the days. */
@Composable
private fun ReadLine(item: JournalReadItem, longestMillis: Long, color: Color) {
    val figures = MaterialTheme.typography.labelMedium.copy(fontFeatureSettings = "tnum")
    val amount = @Composable { modifier: Modifier ->
        Text(item.amount().orEmpty(), modifier, style = figures, color = color, fontWeight = FontWeight.ExtraBold, maxLines = 1)
    }
    val days = @Composable {
        if (item.readingDays > 0) {
            Text(item.readingDays.counted("day"), style = figures, color = LocalLoopColors.current.muted, maxLines = 1)
        }
    }
    Column {
        if (longestMillis > 0L && item.readingMillis > 0L) {
            AppProgressBar(
                fraction = item.readingMillis.toFloat() / longestMillis,
                height = 4.dp, progressColor = color, trackColor = LocalLoopColors.current.onBackground.copy(alpha = CoverQuietAlpha),
                modifier = Modifier.fillMaxWidth().padding(vertical = AppLayout.headingGap),
            )
        }
        // Larger text doesn't fit the two beside each other under a cover.
        if (LocalDensity.current.fontScale > LargeFontScale) {
            Column {
                amount(Modifier)
                days()
            }
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                amount(Modifier.weight(1f))
                days()
            }
        }
    }
}

/** Finished: how many, and their covers, the latest first, with the day and the rating. A lone one gets the room. */
@Composable
internal fun JournalFinishedPanel(
    overview: JournalPeriodOverview,
    covers: JournalCovers,
    innerWidth: Dp,
    onOpenItem: (JournalItemSummary) -> Unit,
    onSeeAll: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val titles = remember(overview) { overview.browserTitles(waitingOnly = false) }
    if (titles.isEmpty()) return
    JournalPanel(light = LoopLight.finished, modifier = modifier) {
        JournalFigure(value = titles.size.toString(), label = "finished") {
            JournalPanelLink("See all", "See all Finished", onSeeAll)
        }
        val only = titles.singleOrNull()
        if (only != null) {
            OnlyFinished(only, covers) { onOpenItem(only.summary) }
        } else {
            CoverRow(innerWidth, titles) { _, item, tile ->
                CoverTile(item.summary, covers, onOpen = { onOpenItem(item.summary) }, modifier = tile) {
                    val colors = LocalLoopColors.current
                    val rating = item.summary.entry?.rating
                    Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                        val style = MaterialTheme.typography.labelMedium.copy(fontFeatureSettings = "tnum")
                        Text(
                            text = item.finishedAtEpochMillis?.let(::formatShortDate).orEmpty(), modifier = Modifier.weight(1f),
                            style = style, color = colors.muted, maxLines = 1,
                        )
                        Text(
                            text = rating?.let { "${journalRatingValueLabel(it)} ★" } ?: "Rate",
                            style = style, color = colors.action, fontWeight = FontWeight.ExtraBold, maxLines = 1,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun OnlyFinished(item: JournalReadItem, covers: JournalCovers, onOpen: () -> Unit) {
    val colors = LocalLoopColors.current
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = AppLayout.gridGap)
            .clip(RoundedCornerShape(UnifiedReaderThemeTokens.presentation.coverCornerRadius))
            .clickable(role = Role.Button, onClick = onOpen),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.inset),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        covers.Cover(item.summary, Modifier.width(if (compact) 88.dp else 132.dp))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap / 2)) {
            Text(
                text = item.summary.item.displayTitle, style = MaterialTheme.typography.titleLarge.copy(fontSize = 20.sp),
                fontWeight = FontWeight.Bold, maxLines = 3, overflow = TextOverflow.Ellipsis,
            )
            item.summary.item.displaySubtitle?.let {
                Text(it, style = MaterialTheme.typography.bodyMedium, maxLines = 1, overflow = TextOverflow.Ellipsis)
            }
            JournalSourceLine(item.summary)
            Text(item.browserLine(), style = MaterialTheme.typography.bodyMedium, color = colors.muted)
            val rating = item.summary.entry?.rating
            if (rating == null) {
                AppButton(onClick = onOpen, modifier = Modifier.padding(top = AppLayout.headingGap)) { Text("Rate") }
            } else {
                Text(
                    text = "${journalRatingValueLabel(rating)} ★", style = MaterialTheme.typography.titleMedium,
                    color = colors.action, fontWeight = FontWeight.ExtraBold,
                )
            }
        }
    }
}

/** Its time, or its pages for reading done without a session (on another device). */
internal fun JournalReadItem.amount(): String? = when {
    readingMillis > 0L -> formatJournalMinutes(readingMillis)
    pages > 0 -> pages.counted("page")
    else -> null
}

@Composable
internal fun JournalLoadingCovers(innerWidth: Dp) {
    val pulse = if (LocalAppCardCovered.current) Modifier else Modifier.appSkeletonPulse()
    CoverRow(innerWidth, List(PlaceholderCovers) { it }, pulse) { _, _, tile -> CoverPlaceholder(tile) }
}

private const val PlaceholderCovers = 4
