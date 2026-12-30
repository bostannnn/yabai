package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Box
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.ui.components.AppDialog
import com.example.unifiedreader.ui.components.AppDialogConfirmButton
import com.example.unifiedreader.ui.components.AppDialogDismissButton
import com.example.unifiedreader.ui.components.AppSettingsGroup
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppTextButton

@Composable
internal fun ListUploadRows(extra: AdditionalUploads?, catalog: List<ReadableItem>) {
    if (extra == null || extra.changes.isEmpty()) return
    val titles = remember(catalog, extra.changes) {
        val ids = extra.changes.mapTo(hashSetOf()) { it.itemId }
        catalog.filter { it.id in ids }.associate { it.id to it.libraryPrimaryText() }
    }
    AppSettingsGroup(label = "${extra.source.displayName()} lists") {
        if (extra.changes.any { it.unconfirmed }) {
            SettingsPageLine(
                "${extra.source.displayName()} hasn’t confirmed some changes. Refresh Lists and make those changes again to retry.",
            )
        }
        extra.changes.forEach { change ->
            AppSettingsRow(
                title = titles[change.itemId] ?: "Book ${change.itemId.substringAfterLast(':')}",
                supporting = change.label,
                value = if (change.unconfirmed) "Unconfirmed" else "Waiting",
            )
        }
    }
}

@Composable
internal fun DiscardGoneUploads(state: SyncSettingsUiState) {
    val resolve = state.resolution()
    val discard: (() -> Unit)? = resolve?.let { action -> { action(false) } } ?: state.removedDiscard()
    if (discard == null) return
    var confirmation by remember(state.additional?.resolve, state.goneItems) { mutableStateOf<(() -> Unit)?>(null) }
    Box {
        AppTextButton(onClick = { confirmation = discard }) {
            Text("Discard unsent reading")
        }
        val confirmed = confirmation
        if (confirmed != null) AppDialog(
            onDismissRequest = { confirmation = null },
            title = { SettingsPageLine("Discard unsent reading?") },
            text = {
                val changes = if (state.goneItems.any { it.artifactLabel == "Highlight" }) "reading and highlight" else "reading"
                SettingsPageLine("This deletes the unavailable $changes changes shown here.")
            },
            dismissButton = { AppDialogDismissButton("Cancel", { confirmation = null }) },
            confirmButton = {
                AppDialogConfirmButton("Discard", destructive = true, onClick = {
                    confirmation = null
                    confirmed()
                })
            },
        )
    }
}
