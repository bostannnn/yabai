package com.example.unifiedreader

import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.supportsManualReadStatusAction
import com.example.unifiedreader.core.model.progress.ProgressSyncLocator
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalRepository
import javax.inject.Inject

data class ReadStatusChangeResult(
    val applied: Boolean,
)

class ApplyReadStatusChangeUseCase @Inject constructor(
    private val progressSyncStore: ProgressSyncStore,
    private val journalRepository: JournalRepository? = null,
) {
    suspend operator fun invoke(
        item: ReadableItem,
        markAsRead: Boolean,
    ): ReadStatusChangeResult {
        val updateJournal = begin(item, markAsRead) ?: return ReadStatusChangeResult(applied = false)
        updateJournal()
        return ReadStatusChangeResult(applied = true)
    }

    /** Apply progress at the tap and return only the journal work, with that same timestamp. */
    fun begin(item: ReadableItem, markAsRead: Boolean): (suspend () -> Unit)? {
        if (!item.supportsManualReadStatusAction()) return null
        val updatedAtEpochMillis = System.currentTimeMillis()
        applyLocalReadStatus(item, markAsRead, updatedAtEpochMillis)
        return { updateLocalJournalReadStatus(item, markAsRead, updatedAtEpochMillis) }
    }

    private fun applyLocalReadStatus(
        item: ReadableItem,
        markAsRead: Boolean,
        updatedAtEpochMillis: Long,
    ) {
        progressSyncStore.saveProgress(
            item = item,
            locator = ProgressSyncLocator(
                locatorType = LocatorType.PERCENT,
                percent = if (markAsRead) 1.0 else 0.0,
            ),
            isFinished = markAsRead,
            isExplicitUnreadReset = !markAsRead,
            syncState = SyncState.DIRTY,
            pageCount = item.pageCount,
            updatedAtEpochMillis = updatedAtEpochMillis,
        )
        if (!markAsRead) {
            progressSyncStore.clearLocalReaderPosition(item)
        }
    }

    private suspend fun updateLocalJournalReadStatus(
        item: ReadableItem,
        markAsRead: Boolean,
        updatedAtEpochMillis: Long,
    ) {
        val repository = journalRepository ?: return
        if (markAsRead) {
            repository.recordReaderProgress(
                JournalProgressInput(
                    item = item,
                    page = item.pageCount,
                    percent = 1.0,
                    pageCount = item.pageCount,
                    isFinished = true,
                    occurredAtEpochMillis = updatedAtEpochMillis,
                ),
            )
        } else {
            // A finish from the last day was a mistake to undo; an older one is a read worth keeping,
            // and the book's reading days stay either way.
            repository.takeBackFinishesSince(item.id, updatedAtEpochMillis - MarkUnreadTakeBackMillis)
        }
    }
}

private const val MarkUnreadTakeBackMillis = 24L * 60 * 60 * 1000
