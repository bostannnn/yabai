package com.example.unifiedreader.feature.journal

import androidx.compose.runtime.Composable
import androidx.compose.runtime.staticCompositionLocalOf
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal class JournalSourceLabels(
    private val showHeaders: Boolean = false,
    val rows: Map<String, String> = emptyMap(),
) {
    fun header(book: JournalItemSummary): String? = book.item.sourceType.journalName().takeIf { showHeaders }
}

/** Compare the same series and issue text as Days. These keys never enter an item lookup or a count. */
internal fun journalSourceLabels(
    books: List<JournalItemSummary>,
    choice: JournalSourceChoice,
): JournalSourceLabels {
    if (choice.source != null || books.none { it.item.sourceType != books.first().item.sourceType }) {
        return JournalSourceLabels()
    }
    val rows = buildMap<String, String> {
        val byTitle = books.groupBy { it.daysTitle().trim().lowercase() }
        for ((title, copies) in byTitle) {
            if (title.isEmpty() || copies.all { it.item.sourceType == copies.first().item.sourceType }) continue
            for (book in copies) put(book.item.itemId, book.item.sourceType.journalName())
        }
    }
    return JournalSourceLabels(true, rows)
}

internal val LocalJournalSourceLabels = staticCompositionLocalOf { JournalSourceLabels() }

@Composable
internal fun JournalSourceLine(book: JournalItemSummary, header: Boolean = false) {
    val labels = LocalJournalSourceLabels.current
    val name = if (header) labels.header(book) else labels.rows[book.item.itemId]
    if (name != null) AppBookRowLine(name, color = LocalLoopColors.current.muted, maxLines = 2)
}
