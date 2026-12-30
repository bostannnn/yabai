package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.feature.journal.JournalDisplay
import kotlinx.coroutines.delay

/** Warm the scoped Journal after library load. Only the Journal reads the resulting display. */
@Composable
internal fun rememberWarmJournalSnapshot(
    viewModel: AppViewModel,
    uiState: AppUiState,
): State<JournalDisplay?>? {
    var isWarm by remember { mutableStateOf(false) }
    val isLibraryLoaded = uiState.hydratedSources.isNotEmpty()
    LaunchedEffect(isLibraryLoaded) {
        if (!isLibraryLoaded || isWarm) return@LaunchedEffect
        delay(JOURNAL_WARMUP_DELAY_MILLIS)
        isWarm = true
    }
    val open = uiState.topLevel == TopLevelDestination.Journal
    val store = viewModel.journalDisplay
    SideEffect { store.setRail(uiState.selectedSource) }
    return if (isWarm || open) {
        val context = LocalContext.current
        LaunchedEffect(store) { store.prepare(context) }
        store.display.collectAsStateWithLifecycle()
    } else {
        null
    }
}

/** After the library loads, so the snapshot doesn't compete with its first recompute. */
private const val JOURNAL_WARMUP_DELAY_MILLIS = 1_500L
