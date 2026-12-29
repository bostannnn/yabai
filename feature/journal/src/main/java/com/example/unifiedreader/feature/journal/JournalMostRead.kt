package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * Most read: each kind (authors, genres, writers, artists, tags) with its top names, as many kinds across as
 * fit. A name lies on a bar as long as its count; the rest are behind All categories.
 */
@Composable
internal fun JournalMostReadPanel(
    groups: List<JournalMostReadGroup>,
    finishedCount: Int,
    innerWidth: Dp,
    onRowSelected: (JournalMostReadGroup, JournalFacetRow) -> Unit,
    onSeeAll: (JournalMostReadGroup) -> Unit,
    modifier: Modifier = Modifier,
) {
    val first = groups.firstOrNull() ?: return
    val columns = journalMostReadColumns(innerWidth, groups.size)
    JournalPanel(light = LoopLight.mostRead, modifier = modifier) {
        JournalPanelTitle("Most read", line = "From the $finishedCount you finished") {
            JournalPanelLink("All", "All categories") { onSeeAll(first) }
        }
        Column(Modifier.padding(top = AppLayout.gridGap), verticalArrangement = Arrangement.spacedBy(AppLayout.inset)) {
            groups.chunked(columns).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap)) {
                    row.forEach { group -> MostReadGroup(group, { onRowSelected(group, it) }, Modifier.weight(1f)) }
                    repeat(columns - row.size) { Box(Modifier.weight(1f)) }
                }
            }
        }
    }
}

@Composable
private fun MostReadGroup(group: JournalMostReadGroup, onRowSelected: (JournalFacetRow) -> Unit, modifier: Modifier = Modifier) {
    val most = group.rows.maxOf { it.row.count }.coerceAtLeast(1)
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(group.title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.Bold)
        group.rows.take(MostReadVisibleRows).forEach { row ->
            JournalCountRow(row.row.label, row.row.count, most, onClick = { onRowSelected(row.row) })
        }
    }
}

/** Most read names open their books. Sitting lengths have the same scale and no tap action. */
@Composable
internal fun JournalCountRow(
    label: String,
    count: Int,
    largest: Int,
    modifier: Modifier = Modifier,
    onClick: (() -> Unit)? = null,
) {
    val colors = LocalLoopColors.current
    val fill = if (colors.highContrast) colors.action.copy(alpha = ContrastFillAlpha) else colors.onBackground.copy(alpha = FillAlpha)
    val corner = UnifiedReaderThemeTokens.presentation.coverCornerRadius
    val action = if (onClick == null) Modifier.semantics(mergeDescendants = true) {} else {
        Modifier.clickable(role = Role.Button, onClick = onClick)
    }
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(corner))
            .drawBehind {
                val bar = Size(size.width * count / largest, size.height)
                drawRoundRect(fill, size = bar, cornerRadius = CornerRadius(corner.toPx()))
            }
            .then(action)
            .heightIn(min = RowHeight)
            .padding(horizontal = AppLayout.headingGap),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = label, modifier = Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium,
            fontWeight = FontWeight.SemiBold, maxLines = if (onClick == null) Int.MAX_VALUE else 1, overflow = TextOverflow.Ellipsis,
        )
        Text(count.toString(), style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold)
    }
}

/** Kinds across: as many as leave each name room, and no more than there are. */
internal fun journalMostReadColumns(width: Dp, groups: Int): Int =
    ((width + AppLayout.sectionGap) / (GroupMinWidth + AppLayout.sectionGap)).toInt().coerceIn(1, groups.coerceAtLeast(1))

/** A name, what it counts, and a bar against the kind's top name: a row of a kind's See all. */
@Composable
internal fun JournalMostReadRowItem(
    row: JournalMostReadRow,
    maxCount: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(UnifiedReaderThemeTokens.presentation.controlCornerRadius))
            .clickable(onClick = onClick)
            .padding(vertical = AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap), verticalAlignment = Alignment.Bottom) {
            Text(
                text = row.row.label,
                modifier = Modifier.weight(1f),
                style = MaterialTheme.typography.bodyLarge.copy(fontSize = 15.sp),
                fontWeight = FontWeight.SemiBold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                text = row.countLabel,
                style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp),
                fontWeight = FontWeight.SemiBold,
                color = colors.muted,
                maxLines = 1,
            )
        }
        Box(Modifier.fillMaxWidth().height(4.dp).clip(CircleShape).background(colors.hair)) {
            Box(Modifier.fillMaxWidth(row.row.count.toFloat() / maxCount).height(4.dp).clip(CircleShape).background(colors.action))
        }
    }
}

private val GroupMinWidth = 176.dp
private val RowHeight = 40.dp
private const val MostReadVisibleRows = 4
private const val FillAlpha = 0.14f
// White over the raised ground gives the bar 3:1 contrast while keeping white text above 4.5:1.
private const val ContrastFillAlpha = 0.36f
