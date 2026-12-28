package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.repository.JournalEntrySaveUseCase
import com.example.unifiedreader.feature.reader.core.ReaderActiveSessionTracker
import com.example.unifiedreader.journal.JournalReadingSessionInput
import com.example.unifiedreader.journal.JournalReadingSessionRecorder
import com.example.unifiedreader.journal.JournalRepository
import com.example.unifiedreader.journal.JournalWriteQueue
import com.example.unifiedreader.journal.JournalEventRecorder
import com.example.unifiedreader.journal.JournalProgressInput
import com.example.unifiedreader.feature.reader.comics.ComicReaderProgressStore
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.plus
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class JournalRecordingAdaptersTest {
    @Test
    fun `a pending delete drops the old flush and pages but keeps a newer visit`() = runTest {
        checkVisitAfterDelete(pending = true)
    }

    @Test
    fun `a completed delete drops the old flush and pages but keeps a newer visit`() = runTest {
        checkVisitAfterDelete(pending = false)
    }

    private fun TestScope.checkVisitAfterDelete(pending: Boolean) {
        val release = CompletableDeferred<Unit>()
        val commits = mutableListOf<String>()
        val writes = JournalWriteQueue(this)
        var failDelete = false
        val repository = object : JournalRepository by FakeJournalRepository(), JournalReadingSessionRecorder {
            override val journalWrites = writes

            override suspend fun recordReaderProgress(input: JournalProgressInput) {
                commits += "page ${input.page}"
            }

            override suspend fun recordReadingSession(input: JournalReadingSessionInput) {
                commits += "session ${input.startedAtEpochMillis}"
            }

            override suspend fun deleteItemJournal(itemId: String) {
                release.await()
                if (failDelete) error("delete failed")
                commits += "delete"
            }
        }
        val comics = JournalRecordingComicReaderProgressStore(
            RecordingAdaptersFakeComicReaderProgressStore(initialPage = 1), repository, scope = this,
        )
        val pages = JournalRecordingReaderSessionStore(RecordingAdaptersFakeReaderSessionStore(), repository, scope = this)
        var now = 100L
        val tracker = ReaderActiveSessionTracker(testComic, repository, this) { now }
        val actions = AppJournalActions(repository, JournalEntrySaveUseCase(repository), this) {}

        tracker.start(2, 0.2)
        val firstVisit = checkNotNull(tracker.journalVisit)
        actions.delete(testComic.id)
        if (!pending) release.complete(Unit)
        runCurrent()
        assertEquals(!pending, commits.isNotEmpty())

        now = 200L
        tracker.flushAndReset(3, 0.3, 10)
        comics.savePage(testComic, 2, 10, isFinished = false, journalVisit = firstVisit)
        pages.saveProgress(testComic, ReaderLocator(LocatorType.PAGE, page = 3, journalVisit = firstVisit))
        tracker.start(4, 0.4)
        val secondVisit = checkNotNull(tracker.journalVisit)
        // Both readers can deliver an old page after the same book has already reopened.
        comics.savePage(testComic, 3, 10, isFinished = false, journalVisit = firstVisit)
        pages.saveProgress(testComic, ReaderLocator(LocatorType.PAGE, page = 2, journalVisit = firstVisit))
        pages.saveProgress(testComic, ReaderLocator(LocatorType.PAGE, page = 4, journalVisit = secondVisit))
        comics.savePage(testComic, 5, 10, isFinished = false, journalVisit = secondVisit)
        now = 300L
        tracker.flushAndReset(5, 0.5, 10)
        release.complete(Unit)
        runCurrent()

        assertEquals(listOf("delete", "page 5", "page 6", "session 200"), commits)

        failDelete = true
        tracker.start(5, 0.5)
        actions.delete(testComic.id)
        now = 400L
        tracker.flushAndReset(6, 0.6, 10)
        runCurrent()
        assertEquals("session 300", commits.last())
    }

    @Test
    fun `reverse dispatch preserves page finish session and delete order`() = runTest {
        val pending = ArrayDeque<Runnable>()
        val reverse = object : CoroutineDispatcher() {
            override fun dispatch(context: CoroutineContext, block: Runnable) {
                pending.addLast(block)
            }
        }
        val scope = this + reverse
        val commits = mutableListOf<String>()
        val repository = object : JournalRepository by FakeJournalRepository(), JournalReadingSessionRecorder {
            override val journalWrites = JournalWriteQueue(scope)

            override suspend fun recordReaderProgress(input: JournalProgressInput) {
                commits += if (input.isFinished) "finish" else "page"
            }

            override suspend fun recordReadingSession(input: JournalReadingSessionInput) {
                commits += "session"
            }

            override suspend fun deleteItemJournal(itemId: String) {
                commits += "delete"
            }
        }
        val comics = JournalRecordingComicReaderProgressStore(
            RecordingAdaptersFakeComicReaderProgressStore(initialPage = 1), repository, scope = scope,
        )
        val pages = JournalRecordingReaderSessionStore(RecordingAdaptersFakeReaderSessionStore(), repository, scope = scope)
        val recorder = RemoteAwareJournalReadingSessionRecorder(
            repository, RemoteItemLocalAvailability(emptyList()), RemoteSourceConnectivityPolicy(),
        )
        var now = 100L
        val tracker = ReaderActiveSessionTracker(testComic, recorder, scope) { now }
        val actions = AppJournalActions(repository, JournalEntrySaveUseCase(repository), this) {}

        tracker.start(2, 0.2)
        comics.savePage(testComic, 3, 10, isFinished = false)
        pages.saveProgress(testComic, ReaderLocator(LocatorType.PAGE, page = 9), isFinished = true)
        now = 200L
        tracker.flushAndReset(10, 1.0, 10)
        actions.delete(testComic.id)
        testScheduler.runCurrent()
        while (pending.isNotEmpty()) pending.removeLast().run()
        testScheduler.runCurrent()

        assertEquals(listOf("page", "finish", "session", "delete"), commits)
    }

    @Test
    fun `comic save at restored page does not record journal progress`() = runTest {
        val delegate = RecordingAdaptersFakeComicReaderProgressStore(initialPage = 5)
        val recorder = FakeJournalEventRecorder()
        val store = JournalRecordingComicReaderProgressStore(
            delegate = delegate,
            journalEventRecorder = recorder,
            scope = this,
        )

        store.savePage(item = testComic, pageIndex = 5, pageCount = 10, isFinished = false)
        advanceUntilIdle()

        assertTrue(recorder.inputs.isEmpty())
        assertEquals(5, delegate.loadPage(testComic))
    }

    @Test
    fun `finishing a saved last page records once even after reopening and settling again`() = runTest {
        val delegate = RecordingAdaptersFakeComicReaderProgressStore(initialPage = 9)
        val recorder = FakeJournalEventRecorder()
        val store = JournalRecordingComicReaderProgressStore(delegate, recorder, scope = this)

        store.savePage(testComic, 9, 10, isFinished = false)
        store.savePage(testComic, 9, 10, isFinished = true)
        store.savePage(testComic, 9, 10, isFinished = false)
        store.savePage(testComic, 9, 10, isFinished = true)
        advanceUntilIdle()

        assertTrue(recorder.inputs.single().isFinished)
        assertEquals(10, recorder.inputs.single().page)
    }

    @Test
    fun `comic forward page save records journal progress`() = runTest {
        val delegate = RecordingAdaptersFakeComicReaderProgressStore(initialPage = 5)
        val recorder = FakeJournalEventRecorder()
        val store = JournalRecordingComicReaderProgressStore(
            delegate = delegate,
            journalEventRecorder = recorder,
            scope = this,
        )

        store.savePage(item = testComic, pageIndex = 8, pageCount = 10, isFinished = false)
        advanceUntilIdle()

        assertEquals(1, recorder.inputs.size)
        assertEquals(9, recorder.inputs.single().page)
        assertEquals(0.9, checkNotNull(recorder.inputs.single().percent), 0.0)
    }

    @Test
    fun `comic backward page save records journal progress with the reader visit`() = runTest {
        val delegate = RecordingAdaptersFakeComicReaderProgressStore(initialPage = 9)
        val recorder = FakeJournalEventRecorder()
        val store = JournalRecordingComicReaderProgressStore(
            delegate = delegate,
            journalEventRecorder = recorder,
            visitStartedAt = { itemId -> 500L.takeIf { itemId == testComic.id } },
            scope = this,
        )

        store.savePage(item = testComic, pageIndex = 2, pageCount = 10, isFinished = false)
        advanceUntilIdle()

        val input = recorder.inputs.single()
        assertEquals(3, input.page)
        assertEquals(false, input.isFinished)
        assertEquals(500L, input.visitStartedAtEpochMillis)
    }

    @Test
    fun `session saves carry the reader visit`() = runTest {
        val recorder = FakeJournalEventRecorder()
        val store = JournalRecordingReaderSessionStore(
            delegate = RecordingAdaptersFakeReaderSessionStore(),
            journalEventRecorder = recorder,
            visitStartedAt = { itemId -> 700L.takeIf { itemId == testPdf.id } },
            scope = this,
        )

        store.saveProgress(
            item = testPdf,
            locator = ReaderLocator(locatorType = LocatorType.PAGE, page = 3, percent = 0.4),
            pageCount = 10,
        )
        advanceUntilIdle()

        assertEquals(700L, recorder.inputs.single().visitStartedAtEpochMillis)
    }

    @Test
    fun `comic first automatic page save does not record journal progress`() = runTest {
        val delegate = RecordingAdaptersFakeComicReaderProgressStore(initialPage = null)
        val recorder = FakeJournalEventRecorder()
        val store = JournalRecordingComicReaderProgressStore(
            delegate = delegate,
            journalEventRecorder = recorder,
            scope = this,
        )

        store.savePage(item = testComic, pageIndex = 0, pageCount = 10, isFinished = false)
        advanceUntilIdle()

        assertTrue(recorder.inputs.isEmpty())
        assertEquals(0, delegate.loadPage(testComic))
    }

    @Test
    fun `page locator session saves record one based journal page`() = runTest {
        val delegate = RecordingAdaptersFakeReaderSessionStore()
        val recorder = FakeJournalEventRecorder()
        val store = JournalRecordingReaderSessionStore(
            delegate = delegate,
            journalEventRecorder = recorder,
            scope = this,
        )

        store.saveProgress(
            item = testPdf,
            locator = ReaderLocator(
                locatorType = LocatorType.PAGE,
                page = 0,
                percent = 0.1,
            ),
            pageCount = 10,
        )
        advanceUntilIdle()

        assertEquals(1, recorder.inputs.size)
        assertEquals(1, recorder.inputs.single().page)
        assertEquals(0.1, checkNotNull(recorder.inputs.single().percent), 0.0)
    }
}

private class FakeJournalEventRecorder : JournalEventRecorder {
    val inputs = mutableListOf<JournalProgressInput>()

    override suspend fun recordReaderProgress(input: JournalProgressInput) {
        inputs += input
    }
}

private class RecordingAdaptersFakeComicReaderProgressStore(
    initialPage: Int?,
) : ComicReaderProgressStore {
    private val savedPages = MutableStateFlow(
        initialPage?.let { mapOf(testComic.id to it) }.orEmpty(),
    )

    override val isHydratedFlow = MutableStateFlow(true)
    override val savedPagesFlow = savedPages

    private var finished = false
    override fun isFinished(item: ReadableItem) = finished

    override fun loadPage(item: ReadableItem): Int? = savedPages.value[item.id]

    override fun savePage(
        item: ReadableItem,
        pageIndex: Int,
        pageCount: Int,
        isFinished: Boolean,
    ) {
        val safePageIndex = pageIndex.coerceIn(0, (pageCount - 1).coerceAtLeast(0))
        if (safePageIndex != loadPage(item) || isFinished) finished = isFinished
        savedPages.value = savedPages.value + (item.id to safePageIndex)
    }
}

private class RecordingAdaptersFakeReaderSessionStore : ReaderSessionStore {
    private val progressState = MutableStateFlow<Map<String, ReaderProgressSnapshot>>(emptyMap())
    private val sessionState = MutableStateFlow<Map<String, ReaderSessionSnapshot>>(emptyMap())

    override val isHydratedFlow: StateFlow<Boolean> = MutableStateFlow(true)
    override val progressByItemIdFlow: StateFlow<Map<String, ReaderProgressSnapshot>> = progressState
    override val sessionByItemIdFlow: StateFlow<Map<String, ReaderSessionSnapshot>> = sessionState

    override fun getProgress(item: ReadableItem): ReaderProgressSnapshot? = progressState.value[item.id]

    override fun saveProgress(
        item: ReadableItem,
        locator: ReaderLocator,
        isFinished: Boolean,
        isExplicitUnreadReset: Boolean,
        syncState: SyncState,
        pageCount: Int?,
        updatedAtEpochMillis: Long,
    ) {
        progressState.value = progressState.value + (
            item.id to ReaderProgressSnapshot(
                itemId = item.id,
                locatorType = locator.locatorType,
                page = locator.page,
                cfi = locator.cfi,
                percent = locator.percent,
                isFinished = isFinished,
                isExplicitUnreadReset = isExplicitUnreadReset,
                syncState = syncState,
                updatedAtEpochMillis = updatedAtEpochMillis,
            )
        )
    }

    override suspend fun replaceProgressIfCurrent(
        expected: ReaderProgressSnapshot,
        replacement: ReaderProgressSnapshot?,
    ): Boolean = false

    override fun getSession(item: ReadableItem): ReaderSessionSnapshot? = sessionState.value[item.id]

    override fun updateSession(
        itemId: String,
        pageCount: Int?,
        preferences: Map<String, String>,
    ) {
        val existing = sessionState.value[itemId] ?: ReaderSessionSnapshot(itemId = itemId)
        sessionState.value = sessionState.value + (
            itemId to existing.copy(
                pageCount = pageCount ?: existing.pageCount,
                preferences = existing.preferences + preferences,
            )
        )
    }

    override fun clearProgress(itemId: String) {
        progressState.value = progressState.value - itemId
    }

    override fun clearItem(itemId: String) {
        progressState.value = progressState.value - itemId
        sessionState.value = sessionState.value - itemId
    }

    override fun restoreItem(itemId: String) = Unit
}

private val testComic = ReadableItem(
    id = "local:comic",
    sourceType = SourceType.LOCAL,
    libraryId = "local:library:comics",
    title = "Comic",
    format = FormatType.CBZ,
    kind = ReadableItemKind.COMIC,
    pageCount = 10,
)

private val testPdf = ReadableItem(
    id = "local:pdf",
    sourceType = SourceType.LOCAL,
    libraryId = "local:library:books",
    title = "PDF",
    format = FormatType.PDF,
    kind = ReadableItemKind.BOOK,
    pageCount = 10,
)
