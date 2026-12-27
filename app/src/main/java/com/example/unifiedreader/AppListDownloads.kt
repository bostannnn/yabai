package com.example.unifiedreader

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberUpdatedState
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewModelScope
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.downloads.DownloadQueueActionResult
import com.example.unifiedreader.feature.downloads.DownloadQueueOutcome
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.booksToKeepDownloaded
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * Keep the next 3 downloaded: queues the next unread server books of every list that keeps them
 * when the lists, the library or your reading change (a second after the last change). Each book
 * is asked for once per run of the app; the download queue does the rest once its server answers.
 */
@Composable
internal fun KeepListBooksDownloaded(
    listsViewModel: AppListsViewModel,
    uiState: AppUiState,
    onQueue: (List<ReadableItem>) -> Deferred<DownloadQueueActionResult>,
) {
    val lists by listsViewModel.lists.collectAsStateWithLifecycle()
    if (lists.none(UserList::keepNextDownloaded)) return
    val downloading by rememberUpdatedState(uiState.downloadingRemoteItemIds)
    LaunchedEffect(lists, uiState.items, uiState.progressByItemId, uiState.locallyAvailableRemoteItemIds) {
        delay(1_000)
        val asked = listsViewModel.keepDownloadedAsked
        val alreadyAsked = asked.toSet()
        val toQueue = withContext(Dispatchers.Default) {
            booksToKeepDownloaded(
                lists = lists,
                itemsById = uiState.items.associateBy(ReadableItem::id),
                progressByItemId = uiState.progressByItemId,
                onDevice = uiState.locallyAvailableRemoteItemIds,
                asked = alreadyAsked,
            )
        }
        if (toQueue.isEmpty()) return@LaunchedEffect
        // A fast download can restart this effect before the other server has answered.
        listsViewModel.viewModelScope.launch {
            queueListBooks(toQueue, asked, downloading) { batch -> onQueue(batch).await() }
        }
    }
}

internal suspend fun queueListBooks(
    books: List<ReadableItem>,
    asked: MutableSet<String>,
    downloading: Set<String>,
    enqueue: suspend (List<ReadableItem>) -> DownloadQueueActionResult,
) {
    for (group in books.groupBy(ReadableItem::sourceType).values) {
        val batch = group.filterNot { it.id in asked || it.id in downloading }
        if (batch.isEmpty()) continue
        val result = enqueue(batch)
        if (result.outcome == DownloadQueueOutcome.AlreadyQueued && batch.size > 1) {
            // A manual download may have won the race since the last active IDs snapshot.
            for (book in batch) asked += enqueue(listOf(book)).queuedItemIds
        } else {
            asked += result.queuedItemIds
        }
    }
}
