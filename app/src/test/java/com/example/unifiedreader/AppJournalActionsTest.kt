package com.example.unifiedreader

import android.util.Log
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.data.repository.JournalEntrySaveUseCase
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.journal.JournalRepository
import com.example.unifiedreader.journal.JournalWriteQueue
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import java.io.IOException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.shadows.ShadowLog

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppJournalActionsTest {
    private val book = sampleItem(format = FormatType.PDF)
    private val other = book.copy(id = "other")
    private val ref = JournalItemRef(
        itemId = book.id, sourceType = book.sourceType, libraryId = book.libraryId, itemTitle = book.title,
        coverUrl = book.coverUrl, itemKind = book.kind, format = book.format,
    )

    @Test
    fun `cancelling the middle write cannot let a delete overtake a blocked save`() = runTest {
        val writes = JournalWriteQueue(this)
        val release = CompletableDeferred<Unit>()
        val commits = mutableListOf<String>()
        writes.submit(book.id, "save") {
            release.await()
            commits += "save"
        }
        val middle = writes.submit(book.id, "edit") { commits += "edit" }
        writes.submit(book.id, "delete") { commits += "delete" }
        runCurrent()
        middle.cancel()
        runCurrent()
        assertTrue(commits.isEmpty())

        release.complete(Unit)
        runCurrent()
        assertEquals(listOf("save", "delete"), commits)
    }

    @Test
    fun `mark unread waits for the earlier journal edit and leaves a subsequent reader save alone`() = runTest {
        val release = CompletableDeferred<Unit>()
        val cutoffs = mutableListOf<Long>()
        val repository = object : JournalRepository by FakeJournalRepository() {
            override suspend fun saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) {
                release.await()
            }

            override suspend fun takeBackFinishesSince(itemId: String, sinceEpochMillis: Long) {
                cutoffs += sinceEpochMillis
            }
        }
        withJournal(repository) { model ->
            model.saveJournalEntry(ref, 7, "draft")
            runCurrent()
            model.onSetReadStatus(book, markAsRead = false)
            val store = model.readerSessionStore
            runCurrent()
            assertNull(store.getProgress(book))
            assertTrue(cutoffs.isEmpty())

            release.complete(Unit)
            runCurrent()
            val reset = checkNotNull(store.getProgress(book))
            assertTrue(reset.isExplicitUnreadReset)
            assertEquals(listOf(reset.updatedAtEpochMillis - 24L * 60 * 60 * 1000), cutoffs)
            store.saveProgress(book, ReaderLocator(LocatorType.PAGE, page = 8))
            val saved = checkNotNull(store.getProgress(book))
            runCurrent()
            assertEquals(saved, store.getProgress(book))
        }
    }

    @Test
    fun `a local progress failure is logged and reported without submitting a journal update`() = runTest {
        val failure = IOException("position reset failed")
        val progress = object : ProgressSyncStore by ReaderSessionProgressStoreAdapter(FakeReaderSessionStore()) {
            override fun clearLocalReaderPosition(item: ReadableItem) {
                throw failure
            }
        }
        var journalUpdates = 0
        val repository = object : JournalRepository by FakeJournalRepository() {
            override suspend fun takeBackFinishesSince(itemId: String, sinceEpochMillis: Long) {
                journalUpdates++
            }
        }
        val controller = AppLibraryReadStatusController(ApplyReadStatusChangeUseCase(progress, repository))
        val messages = mutableListOf<AppToastMessage>()

        controller.setReadStatus(listOf(book), false, JournalWriteQueue(this), this, ReadStatusCallbacks { messages += it })
        runCurrent()

        assertEquals(0, journalUpdates)
        assertEquals(AppToastIcon.Error, messages.single().icon)
        assertEquals("Couldn't update reading progress on this device", messages.single().text)
        assertTrue(ShadowLog.getLogsForTag("LibraryReadStatus").any { it.type == Log.WARN && it.throwable === failure })
    }

    @Test
    fun `read status reports one result per selection including a journal failure`() = runTest {
        val repository = object : JournalRepository by FakeJournalRepository() {
            override suspend fun takeBackFinishesSince(itemId: String, sinceEpochMillis: Long) {
                if (itemId == book.id) throw IOException("reset failed")
            }
        }
        val controller = AppLibraryReadStatusController(
            ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(FakeReaderSessionStore()), repository),
        )
        val writes = JournalWriteQueue(this)
        val messages = mutableListOf<AppToastMessage>()
        val items = listOf(book, other)
        val callbacks = ReadStatusCallbacks { messages += it }
        controller.setReadStatus(items, true, writes, this, callbacks)
        runCurrent()
        assertEquals("2 books marked as finished", messages.single().text)

        controller.setReadStatus(items, false, writes, this, callbacks)
        runCurrent()
        assertEquals(listOf(AppToastIcon.Done, AppToastIcon.Error), messages.map { it.icon })
    }

    @Test
    fun `a blocked rating cannot overtake the review or restore a deleted entry`() = runTest {
        val release = CompletableDeferred<Unit>()
        val commits = mutableListOf<String>()
        val repository = object : JournalRepository by FakeJournalRepository() {
            override suspend fun saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) {
                if (rating == 2) release.await()
                commits += "$rating $reviewText"
            }

            override suspend fun deleteItemJournal(itemId: String) {
                commits += "delete"
            }
        }

        withJournal(repository) { model ->
            model.saveJournalEntry(ref, 2, "draft")
            model.saveJournalEntry(ref, 9, "final")
            model.deleteItemJournal(book.id)
            model.saveJournalEntry(ref.copy(itemId = other.id), 7, "other")
            runCurrent()
            assertEquals(listOf("7 other"), commits)

            release.complete(Unit)
            runCurrent()
            assertEquals(listOf("7 other", "2 draft", "9 final", "delete"), commits)
        }
    }

    @Test
    fun `mark unread wins for every book in a pending mark read selection`() = runTest {
        val release = CompletableDeferred<Unit>()
        val finished = mutableSetOf<String>()
        val resets = mutableSetOf<String>()
        val repository = object : JournalRepository by FakeJournalRepository() {
            override suspend fun recordReaderProgress(input: JournalProgressInput) {
                if (input.item.id == book.id) release.await()
                finished += input.item.id
            }

            override suspend fun takeBackFinishesSince(itemId: String, sinceEpochMillis: Long) {
                finished -= itemId
                resets += itemId
            }
        }

        withJournal(repository) { model ->
            model.onSetReadStatus(listOf(book, other), markAsRead = true)
            model.onSetReadStatus(listOf(book, other), markAsRead = false)
            runCurrent()
            assertEquals(setOf(other.id), resets)
            release.complete(Unit)
            runCurrent()
            assertEquals(setOf(book.id, other.id), resets)
            assertTrue(finished.isEmpty())
            for (item in listOf(book, other)) {
                val progress = checkNotNull(model.readerSessionStore.getProgress(item))
                assertTrue(progress.isExplicitUnreadReset && !progress.isFinished)
            }
        }
    }

    @Test
    fun `failed save and delete show errors and a later delete still succeeds`() = runTest {
        val messages = mutableListOf<AppToastMessage>()
        val repository = object : JournalRepository by FakeJournalRepository() {
            var attempts = 0

            override suspend fun saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) {
                throw IOException("save failed")
            }

            override suspend fun deleteItemJournal(itemId: String) {
                if (++attempts == 1) throw IOException("delete failed")
            }
        }
        val actions = AppJournalActions(repository, JournalEntrySaveUseCase(repository), this) { messages += it }

        actions.save(ref, 7, "draft")
        actions.delete(book.id)
        actions.delete(book.id)
        assertTrue(messages.isEmpty())
        runCurrent()

        assertEquals(listOf(AppToastIcon.Error, AppToastIcon.Error, AppToastIcon.Removed), messages.map { it.icon })
    }

    private fun TestScope.withJournal(repository: JournalRepository, scenario: (AppViewModel) -> Unit) {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        var viewModel: AppViewModel? = null
        try {
            viewModel = createViewModel(sampleItems = listOf(book, other), journalRepository = repository)
            runCurrent()
            scenario(viewModel)
        } finally {
            viewModel?.let(::clearViewModel)
            runCurrent()
            Dispatchers.resetMain()
        }
    }
}
