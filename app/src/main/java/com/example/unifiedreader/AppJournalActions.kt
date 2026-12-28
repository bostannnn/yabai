package com.example.unifiedreader

import com.example.unifiedreader.data.repository.JournalEntrySaveUseCase
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalRepository
import com.example.unifiedreader.journal.JournalWriteQueue
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

internal class AppJournalActions(
    private val repository: JournalRepository,
    private val saveEntry: JournalEntrySaveUseCase,
    private val scope: CoroutineScope,
    private val showToast: (AppToastMessage) -> Unit,
) {
    val writes = repository.journalWrites ?: JournalWriteQueue(scope)

    fun save(item: JournalItemRef, rating: Int?, reviewText: String) {
        val result = writes.submit(item.itemId, "save journal entry") { saveEntry(item, rating, reviewText) }
        scope.launch {
            if (result.await().isFailure) showToast(journalError("Couldn't save your journal entry"))
        }
    }

    fun delete(itemId: String) {
        val result = writes.submitDelete(itemId) { repository.deleteItemJournal(itemId) }
        scope.launch {
            if (result.await().isSuccess) {
                showToast(AppToastMessage(text = "Removed from your journal", icon = AppToastIcon.Removed))
            } else {
                showToast(journalError("Couldn't remove this book from your journal"))
            }
        }
    }
}

internal fun journalError(text: String) = AppToastMessage(text = text, icon = AppToastIcon.Error)
