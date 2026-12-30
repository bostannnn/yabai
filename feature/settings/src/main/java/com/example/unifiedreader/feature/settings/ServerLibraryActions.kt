package com.example.unifiedreader.feature.settings

import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.unifiedreader.SourceCapability
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.ui.components.AppButtonSpinner
import com.example.unifiedreader.ui.components.AppCheckRow
import com.example.unifiedreader.ui.components.AppDialog
import com.example.unifiedreader.ui.components.AppDialogConfirmButton
import com.example.unifiedreader.ui.components.AppDialogDismissButton

class ServerLibraryActions(
    val open: () -> Unit,
    val sync: (Set<String>) -> Unit,
    val cancel: () -> Unit,
    val showSeries: (String, Boolean) -> Unit = { _, _ -> },
)

data class LibraryPickerRequest(
    val libraries: List<Library>,
    val inPlace: Boolean = false,
    val failed: Boolean = false,
) {
    fun shouldLoad(refresh: Boolean) = refresh || libraries.isEmpty()

    fun refreshed(result: List<Library>?, cached: List<Library> = libraries): LibraryPickerRequest {
        val available = result ?: cached.ifEmpty { libraries }
        return copy(libraries = available, failed = available.isEmpty())
    }
}

internal val SourceSettingsEntry.canChooseLibraries: Boolean
    get() = SourceCapability.LIBRARY_LIST in sourceType.profile.capabilities &&
        actions.libraries != null && connection.hasStoredSession

/** Preselect everything only for a first choice. Stale IDs never expand the selection. */
internal fun selectedLibraryIds(libraries: List<Library>, saved: Set<String>): Set<String> =
    libraries.mapTo(linkedSetOf(), Library::id).let { if (saved.isEmpty()) it else it.intersect(saved) }

internal fun RemoteSourceConnectionUiState.libraryChoiceLine(): String {
    val ids = librarySync?.takeUnless { it.needsChoice }?.ids.orEmpty()
    val total = availableLibraries.size
    val selected = availableLibraries.count { it.id in ids }
    return when {
        total == 0 && ids.isNotEmpty() -> "${ids.size} selected"
        total <= 1 && selected == 0 -> "None selected"
        total == 1 -> "1 library"
        selected == total -> "All $total libraries"
        else -> "$selected of $total libraries"
    }
}

@Composable
fun ServerLibraryPicker(
    connection: RemoteSourceConnectionUiState,
    actions: ServerLibraryActions,
    modifier: Modifier = Modifier,
) {
    val request = connection.libraryPicker ?: return
    val libraries = request.libraries
    var edited by rememberSaveable { mutableStateOf<List<String>?>(null) }
    val saved = connection.librarySync?.takeUnless { it.needsChoice }?.ids.orEmpty()
    val selected = edited?.intersect(libraries.mapTo(hashSetOf(), Library::id)) ?: selectedLibraryIds(libraries, saved)
    AppDialog(
        onDismissRequest = actions.cancel,
        modifier = modifier,
        title = { Text("Libraries to sync") },
        text = {
            when {
                request.failed -> ServerProblemText(ServerProblem("Couldn’t load your libraries. Try again."))
                libraries.isEmpty() -> AppButtonSpinner()
                else -> libraries.forEach { library ->
                    val checked = library.id in selected
                    AppCheckRow(
                        label = library.title,
                        checked = checked,
                        onClick = {
                            edited = ArrayList(if (checked) selected - library.id else selected + library.id)
                        },
                    )
                }
            }
        },
        dismissButton = { AppDialogDismissButton("Cancel", actions.cancel) },
        confirmButton = {
            AppDialogConfirmButton("Sync now", enabled = selected.isNotEmpty(), onClick = { actions.sync(selected.toSet()) })
        },
    )
}
