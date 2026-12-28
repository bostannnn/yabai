package com.example.unifiedreader.feature.downloads

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState

/** Catalog availability is a refresh signal only. Discard old results as soon as the inputs change. */
@Composable
fun rememberQueuedFiles(
    snapshot: DownloadEntriesSnapshot,
    availableIds: Set<String>,
    deletionGeneration: Long,
    resolve: suspend (DownloadEntriesSnapshot) -> Map<String, Set<String>>,
): Map<String, Set<String>> {
    val completed = remember(snapshot) { snapshot.completedEntries }
    val changes = remember(snapshot) { snapshot.completionSignature }
    val files = remember(completed, changes, availableIds, deletionGeneration) {
        mutableStateOf<Map<String, Set<String>>>(emptyMap())
    }
    val currentResolve by rememberUpdatedState(resolve)
    val currentSnapshot by rememberUpdatedState(snapshot)
    LaunchedEffect(files) {
        if (completed.isNotEmpty()) files.value = currentResolve(currentSnapshot)
    }
    return files.value
}
