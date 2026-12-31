package com.example.unifiedreader.feature.settings

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.ui.components.AppDialog
import com.example.unifiedreader.ui.components.AppDialogConfirmButton
import com.example.unifiedreader.ui.components.AppDialogDismissButton
import com.example.unifiedreader.ui.components.AppSettingsDefaults
import com.example.unifiedreader.ui.components.AppSettingsGroup
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSettingsRowDivider

internal fun SyncSettingsUiState.discardableBooks(): Map<String, List<SyncSettingsGoneItem>> {
    if (!readingReady) return emptyMap()
    return goneItems.filter { it.isRemovedReading() }.groupBy { it.bookKey }
        .filterValues { rows -> rows.all { it.revision != null } }
}

internal fun SyncSettingsUiState.discardSyncHint(): String? {
    if (!readingReady || discardReading == null) return null
    return "Run Sync now on the server's page to make Discard available.".takeIf {
        goneItems.any { item -> item.isRemovedReading() && item.revision == null }
    }
}

internal fun List<SyncSettingsGoneItem>.discardMessage(title: String): String {
    val source = first().sourceLabel
    val kinds = mapTo(mutableSetOf()) { it.artifactLabel }
    val deleted = listOfNotNull(
        "place".takeIf { "Progress" in kinds },
        "reading time".takeIf { "Reading session" in kinds },
    )
    return buildString {
        append("$title · $source")
        if (deleted.isNotEmpty()) append("\n\nThis deletes your unsent ${deleted.joinToString(" and ")} from this device.")
        if ("Rating or review" in kinds) {
            append("\n\nThis cancels the unsent rating or review upload. A later sync may replace or remove it on this device.")
        }
    }
}

@Composable
internal fun DiscardRemovedReading(state: SyncSettingsUiState, books: Map<String, ReadableItem>) {
    val discard = state.discardReading ?: return
    val choices = state.discardableBooks()
    if (choices.isEmpty()) return
    AppSettingsGroup {
        choices.entries.forEachIndexed { index, (id, items) ->
            if (index > 0) AppSettingsRowDivider(inset = AppSettingsDefaults.dividerInsetNoIcon)
            key(id) {
                val title = books[id]?.libraryPrimaryText() ?: items.first().title
                var confirmation by remember(title) { mutableStateOf<List<SyncSettingsGoneItem>?>(null) }
                AppSettingsRow(
                    title = "Discard", showChevron = false, onClick = { confirmation = items },
                    supporting = if (state.goneBookCount > 1) "$title · ${items.first().sourceLabel}" else null,
                )
                val shown = confirmation
                if (shown != null) DiscardDialog(title, shown, discard) { confirmation = null }
            }
        }
    }
}

@Composable
private fun DiscardDialog(
    title: String,
    shown: List<SyncSettingsGoneItem>,
    discard: (String, List<Any>) -> Unit,
    dismiss: () -> Unit,
) {
    AppDialog(
        onDismissRequest = dismiss,
        title = { SettingsPageLine("Discard unsent reading?") },
        text = { SettingsPageLine(shown.discardMessage(title)) },
        dismissButton = { AppDialogDismissButton("Cancel", dismiss) },
        confirmButton = {
            AppDialogConfirmButton("Discard", destructive = true, onClick = {
                dismiss()
                discard(shown.first().bookKey, shown.map { checkNotNull(it.revision) })
            })
        },
    )
}
