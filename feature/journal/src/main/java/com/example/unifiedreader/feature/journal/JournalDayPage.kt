package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun rememberDaySheet(
    pages: List<JournalSheetPage>,
    model: JournalPage,
    onDismiss: () -> Unit,
): JournalDaySheet? {
    val selected = pages.firstOrNull() as? JournalSheetPage.Day
    val day = remember(model, selected) { selected?.resolve(model.overview, model.counted) }
    if (selected != null && day == null && pages.size == 1) {
        val close by rememberUpdatedState(onDismiss)
        LaunchedEffect(selected) { close() }
    }
    return day
}

internal fun LazyListScope.dayPage(
    sheet: JournalDaySheet?,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onOpenItem: (String) -> Unit,
) {
    val entries = sheet?.entries ?: return
    val single = entries.singleOrNull()?.takeIf { it.window != null }
    if (single == null) item {
        Text(journalDaySummary(sheet.day), style = MaterialTheme.typography.bodyMedium)
    }
    items(entries, key = { entry -> entry.summary.item.itemId }) { entry ->
        JournalSheetBookRow(
            summary = entry.summary,
            line = if (single == null) entry.line() else if (entry.finishedAtEpochMillis != null) "Finished" else "Read",
            showRate = entry.finishedAtEpochMillis != null,
            coverWidth = if (single == null) AppBookRowDefaults.coverWidth else 80.dp,
            coverImageUrlProvider = coverImageUrlProvider,
            onCoverVisible = onCoverVisible,
            onClick = { onOpenItem(entry.summary.item.itemId) },
        )
    }
    if (single != null) item { JournalDayTiming(single) }
}

@Composable
private fun JournalDayTiming(entry: JournalDayEntry) {
    val window = entry.window ?: return
    val colors = LocalLoopColors.current
    val type = MaterialTheme.typography
    Column(
        Modifier.fillMaxWidth().padding(vertical = AppLayout.inset),
        verticalArrangement = Arrangement.spacedBy(AppLayout.inset),
    ) {
        AppDivider(color = colors.hair)
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
            Column(Modifier.weight(1f)) {
                Text("Reading time", style = type.labelLarge)
                Text(
                    formatJournalMinutes(entry.readingMillis),
                    style = type.headlineLarge,
                    fontWeight = FontWeight.Bold,
                    color = colors.positive,
                )
            }
            if (entry.pages > 0) Column(Modifier.weight(1f)) {
                Text("Pages", style = type.labelLarge)
                Text(entry.pages.toString(), style = type.headlineLarge, fontWeight = FontWeight.Bold, color = colors.action)
            }
        }
        Row(
            Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            Text(window.start, style = type.labelLarge)
            AppDivider(Modifier.weight(1f), color = colors.action, thickness = 4.dp)
            Text(window.end, style = type.labelLarge)
        }
    }
}
