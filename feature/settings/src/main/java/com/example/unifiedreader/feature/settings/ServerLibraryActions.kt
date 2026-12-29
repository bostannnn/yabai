package com.example.unifiedreader.feature.settings

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import com.example.unifiedreader.SourceCapability
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.ui.components.AppButtonSpinner
import com.example.unifiedreader.ui.components.AppCheckRow
import com.example.unifiedreader.ui.components.AppDialog
import com.example.unifiedreader.ui.components.AppDialogConfirmButton
import com.example.unifiedreader.ui.components.AppDialogDismissButton

class ServerLibraryActions(
    val load: suspend () -> Set<String>,
    val sync: (Set<String>) -> Unit,
    val remove: () -> Unit,
)

internal val SourceSettingsEntry.canChooseLibraries: Boolean
    get() = SourceCapability.LIBRARY_LIST in sourceType.profile.capabilities &&
        actions.libraries != null && connection.availableLibraries.isNotEmpty()

/** An empty saved set means all. A stale selection must never silently expand to every library. */
internal fun selectedLibraryIds(libraries: List<Library>, saved: Set<String>): Set<String> =
    libraries.mapTo(linkedSetOf(), Library::id).let { if (saved.isEmpty()) it else it.intersect(saved) }

/** Offer the choice before a first sync, including after leaving the setup unfinished. */
@Composable
internal fun rememberLibraryPicker(entry: SourceSettingsEntry): (() -> Unit)? {
    if (!entry.canChooseLibraries) return null
    val actions = checkNotNull(entry.actions.libraries)
    val connection = entry.connection
    var open by rememberSaveable(entry.sourceType) {
        mutableStateOf(entry.lastSyncedAtEpochMillis == null && !connection.isConnecting && !connection.isError)
    }
    if (open && !connection.isConnecting && !connection.isRemoving) {
        LibraryPicker(entry.connection.availableLibraries, actions, close = { open = false })
    }
    return { open = true }
}

@Composable
private fun LibraryPicker(libraries: List<Library>, actions: ServerLibraryActions, close: () -> Unit) {
    var selection by rememberSaveable(libraries) { mutableStateOf<ArrayList<String>?>(null) }
    var failed by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(libraries) {
        if (selection == null) {
            failed = false
            runSuspendCatching { actions.load() }
                .onSuccess { selection = ArrayList(selectedLibraryIds(libraries, it)) }
                .onFailure { failed = true }
        }
    }
    val selected = selection
    AppDialog(
        onDismissRequest = close,
        title = { Text("Libraries to sync") },
        text = {
            when {
                failed -> ServerProblemText(ServerProblem("Couldn’t load your library choices. Try again."))
                selected == null -> AppButtonSpinner()
                else -> libraries.forEach { library ->
                    val checked = library.id in selected
                    AppCheckRow(
                        label = library.title,
                        checked = checked,
                        onClick = { selection = ArrayList(if (checked) selected - library.id else selected + library.id) },
                    )
                }
            }
        },
        dismissButton = { AppDialogDismissButton("Cancel", close) },
        confirmButton = {
            AppDialogConfirmButton(
                "Sync now",
                enabled = !selected.isNullOrEmpty(),
                onClick = {
                    close()
                    actions.sync(selected.orEmpty().toSet())
                },
            )
        },
    )
}
