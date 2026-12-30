package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.JournalDao
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.progress.ProgressSyncSnapshot
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.core.model.remoteItemSourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalReadingSession
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Local only. Serialize with Journal uploads and recheck catalog membership inside Room. */
class DiscardUnsentReadingUseCase @Inject constructor(
    private val progress: ProgressSyncStore,
    private val journal: JournalDao,
    private val locks: JournalUploadLocks,
) {
    fun action(scope: CoroutineScope, onFailure: () -> Unit): (Map<String, List<Any>>) -> Unit = { shown ->
        scope.launch { runSuspendCatching { invoke(shown) }.onFailure { onFailure() } }
    }

    suspend operator fun invoke(shown: Map<String, List<Any>>) = withContext(Dispatchers.IO) {
        for ((id, revisions) in shown) {
            val source = remoteItemSourceType(id)?.takeIf { it == SourceType.GRIMMORY || it == SourceType.KAVITA } ?: continue
            locks.withLock(source) {
                val missing = journal.discardMissingReading(
                    id, source.name,
                    revisions.filterIsInstance<JournalReadingSession>().map { it.toEntity() },
                    revisions.filterIsInstance<ItemJournalEntry>().singleOrNull()?.toEntity(),
                )
                if (missing) discardProgress(id, revisions)
            }
        }
    }

    private suspend fun discardProgress(id: String, revisions: List<Any>) {
        val expected = revisions.filterIsInstance<ProgressSyncSnapshot>().singleOrNull() ?: return
        val pending = expected.syncState == SyncState.DIRTY || expected.syncState == SyncState.FAILED
        if (expected.itemId == id && pending) progress.replaceProgressIfCurrent(expected, null)
    }
}
