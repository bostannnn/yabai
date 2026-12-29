package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.feature.navigation.navigationIcon
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopSecondaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun FirstSyncPage(
    entry: SourceSettingsEntry,
    bar: SourceStartBar,
    sync: FirstSyncState,
    onOpenLibrary: () -> Unit,
    onConnectAnother: (() -> Unit)?,
    onEditDetails: () -> Unit,
    preview: @Composable () -> Unit,
) {
    val choose = rememberLibraryPicker(entry)
    SourceStartPage(
        bar = bar,
        statement = {
            SourceHeading(entry.sourceType, sync.title)
            when {
                sync.failed -> ServerProblemLead(
                    serverProblem(
                        entry.sourceType, sync.detail.orEmpty(), signedIn = true,
                        next = "You're signed in, so you can sync as soon as it answers.",
                    ),
                )
                sync.running -> SourceStartLead("Books appear as they arrive, so you can start reading now.")
                else -> sync.detail?.let { SourceStartLead(it) }
            }
        },
    ) {
        ServerNotices(entry.connection)
        if (!sync.failed && !sync.notStarted) preview()
        if (sync.running) {
            AppProgressBar(fraction = entry.connection.syncProgressFraction, modifier = Modifier.fillMaxWidth())
            Text(
                sync.detail ?: "Syncing", Modifier.padding(top = AppLayout.headingGap, bottom = AppLayout.gridGap),
                style = MaterialTheme.typography.bodyMedium, color = LocalLoopColors.current.muted,
            )
        }
        val wide = Modifier.fillMaxWidth()
        if (sync.failed || sync.notStarted) {
            LoopPrimaryAction(if (sync.failed) "Try again" else "Sync now", AppIcons.Refresh, choose ?: entry.actions.onSync, wide)
            LoopSecondaryAction("Edit details", onEditDetails, wide)
            LoopSecondaryAction("Open library", onOpenLibrary, wide)
        } else {
            LoopPrimaryAction("Open library", entry.sourceType.navigationIcon(), onOpenLibrary, wide)
        }
        if (onConnectAnother != null) LoopSecondaryAction("Connect another", onConnectAnother, wide)
    }
}
