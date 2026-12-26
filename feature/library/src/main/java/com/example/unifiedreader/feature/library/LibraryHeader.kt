package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth

internal const val LibraryHeaderItemKey = "header"

/** In compact windows (phones) the header and the reading card take their compact layouts. */
@Composable
fun isLibraryCompactWindow(): Boolean = currentAppWindowWidth() == AppWindowWidth.Compact

/**
 * The top of a series or a Kavita list: its name as a large title and, for a series, a one-line
 * summary. The source's own home has none (its name is in the search field).
 */
data class LibraryHeader(
    val title: String,
    val summary: String? = null,
    // A series keeps the summary's line while it is unknown; a Kavita list counts in its own top.
    val hasSummaryLine: Boolean = true,
)

/** The large title and its summary; it scrolls with the grid. [compact] (phones) sets the title at 32 sp instead of 46. */
@Composable
internal fun LibraryHeaderBlock(
    header: LibraryHeader,
    compact: Boolean,
    modifier: Modifier = Modifier,
) {
    Column(modifier = modifier.fillMaxWidth()) {
        val colors = LocalLoopColors.current
        Text(
            text = header.title,
            style = MaterialTheme.typography.displaySmall.copy(
                fontWeight = FontWeight.ExtraBold, fontSize = if (compact) 32.sp else 46.sp,
                lineHeight = if (compact) 36.sp else 52.sp, letterSpacing = if (compact) (-1).sp else (-1.6).sp,
            ),
            color = colors.onBackground,
            modifier = Modifier.semantics { heading() },
        )
        if (header.hasSummaryLine) {
            // The line is kept while the summary is still unknown, so the grid does not move when it arrives.
            Text(
                text = header.summary ?: "\u00A0",
                style = MaterialTheme.typography.bodyMedium.copy(fontSize = 14.sp, fontWeight = FontWeight.Medium),
                color = colors.muted,
                modifier = Modifier.padding(top = 8.dp),
            )
        }
    }
}

/** "3 issues · 1 read · 1 in progress" for the issues of one series. */
fun librarySeriesSummary(
    issues: List<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    onDevice: Set<String> = emptySet(),
): String? {
    if (issues.isEmpty()) return null
    val progress = issues.mapNotNull { issue -> progressByItemId[issue.id] }
    val read = progress.count { it.isComplete }
    val inProgress = progress.count { it.readingStatus() == LibraryReadingStatus.IN_PROGRESS }
    val available = issues.count { it.id in onDevice }
    return listOfNotNull(
        countLabel(issues.size, "issue", "issues"),
        "$read read".takeIf { read > 0 },
        "$inProgress in progress".takeIf { inProgress > 0 },
        "$available of ${issues.size} on device".takeIf { available > 0 },
    ).joinToString(" · ")
}

private fun countLabel(count: Int, one: String, many: String): String? = when (count) {
    0 -> null
    1 -> "1 $one"
    else -> "$count $many"
}
