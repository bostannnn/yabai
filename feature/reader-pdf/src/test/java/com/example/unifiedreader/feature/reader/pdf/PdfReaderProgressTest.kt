package com.example.unifiedreader.feature.reader.pdf

import androidx.compose.runtime.saveable.SaverScope
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderActiveSessionTracker
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.journal.JournalReadingSessionInput
import com.example.unifiedreader.journal.JournalReadingSessionRecorder
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.yield
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PdfReaderProgressTest {
    @Test
    fun `leave cannot replay a saved page over a newer pull or its removal`() {
        val item = ReadableItem("pdf", SourceType.KAVITA, "books", title = "Book", format = FormatType.PDF)
        val store = PdfProgressStore()
        val reading = PdfReadingPosition()
        reading.restore(50) { 0 }
        reading.position = reading.position.moveTo(3, 50)
        reading.persist(item, store, 50)
        assertEquals(SyncState.DIRTY, store.getProgress(item)?.syncState)

        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 30), syncState = SyncState.CLEAN)
        reading.persist(item, store, 50)
        assertEquals(30, store.getProgress(item)?.page)
        assertEquals(SyncState.CLEAN, store.getProgress(item)?.syncState)
        store.clearItem(item.id)
        reading.persist(item, store, 50)
        assertNull(store.getProgress(item))

        reading.position = reading.position.moveTo(4, 50)
        reading.persist(item, store, 50)
        assertEquals(4, store.getProgress(item)?.page)
        assertEquals(SyncState.DIRTY, store.getProgress(item)?.syncState)
    }

    @Test
    fun percentResumesAfterLengthIsKnownUnlessStartingOver() {
        val place = ReaderProgressSnapshot("Sample", LocatorType.PERCENT, percent = 0.6)
        assertEquals(5, initialPdfPageIndex(place, 10, ReaderOpenMode.Default))
        assertEquals(0, initialPdfPageIndex(place, 10, ReaderOpenMode.StartFromBeginning))
    }

    @Test
    fun `Read next starts at zero but rotation after a turn restores the new page`() {
        val old = ReaderProgressSnapshot("pdf", LocatorType.PAGE, page = 3)
        val start = ReaderOpenMode.StartFromBeginning
        val scope = object : SaverScope {
            override fun canBeSaved(value: Any) = true
        }
        val reading = PdfReadingPosition()
        assertNull(with(PdfPositionSaver) { scope.save(reading) })
        assertEquals(0, initialPdfPageIndex(old, 4, start))

        reading.position = reading.position.moveTo(2, 4)
        assertNull(reading.position.forSave(4, reading.restored))
        val saved = requireNotNull(with(PdfPositionSaver) { scope.save(reading) })
        val rotated = requireNotNull(PdfPositionSaver.restore(saved))
        assertFalse(rotated.restored)
        assertEquals(2, rotated.position.pageIndex)
        rotated.restore(4) { initialPdfPageIndex(old, 4, start) }
        assertEquals(2, requireNotNull(rotated.position.forSave(4, rotated.restored)).pageIndex)
    }

    @Test
    fun `a stored turn comes back as the page to show and is not saved again`() {
        val scope = object : SaverScope {
            override fun canBeSaved(value: Any) = true
        }
        val saved = listOf<Any>(2, false, true)
        val back = requireNotNull(PdfPositionSaver.restore(saved))
        back.restore(4) { 0 }
        assertEquals(2, back.position.pageIndex)
        assertNull(back.position.forSave(4, back.restored))
        // Another recreation keeps the page, still without a turn to save.
        assertEquals(saved, with(PdfPositionSaver) { scope.save(back) })

        back.position = back.position.moveTo(3, 4)
        assertEquals(3, requireNotNull(back.position.forSave(4, back.restored)).pageIndex)
        assertEquals(listOf<Any>(3, false, false), with(PdfPositionSaver) { scope.save(back) })
    }

    @Test
    fun `Next on the last page survives immediate close and disposal and reopens at the beginning`() {
        val finished = PdfReaderPosition().moveTo(3, 4).next(4)
        val close = requireNotNull(finished.forSave(4, true))
        val dispose = requireNotNull(finished.forSave(4, true))
        assertTrue(close.isFinished)
        assertEquals(close, dispose)
        assertEquals(0, reopen(dispose))
    }

    @Test
    fun `single page finish survives the first autosave and backgrounding`() {
        val finished = PdfReaderPosition().next(1)
        assertTrue(requireNotNull(finished.forSave(1, true)).isFinished)
        assertTrue(requireNotNull(finished.moveTo(1, 1).forSave(1, true)).isFinished)
    }

    @Test
    fun `moving back clears completion and returning to the final page alone does not finish`() {
        val previous = PdfReaderPosition(3).next(4).moveTo(2, 4)
        assertFalse(requireNotNull(previous.forSave(4, true)).isFinished)
        val last = requireNotNull(previous.next(4).forSave(4, true))
        assertFalse(last.isFinished)
        assertEquals(3, reopen(last))
    }

    @Test
    fun `restoring without navigation and waiting for hydration do not rewrite progress`() {
        assertNull(PdfReaderPosition(3).forSave(4, true))
        assertNull(PdfReaderPosition().moveTo(1, 4).forSave(4, false))
    }

    @Test
    fun `dismissing Finish and reading back counts time until leave`() = runBlocking {
        val book = ReadableItem(id = "pdf", libraryId = "local", title = "Book", format = FormatType.PDF, sourceType = SourceType.LOCAL)
        val sessions = mutableListOf<JournalReadingSessionInput>()
        val recorder = object : JournalReadingSessionRecorder {
            override suspend fun recordReadingSession(input: JournalReadingSessionInput) {
                sessions += input
            }
        }
        var now = 100L
        val tracker = ReaderActiveSessionTracker(book, recorder, this) { now }
        val reading = PdfReadingPosition()
        reading.restored = true
        reading.position = PdfReaderPosition(3)
        reading.start(tracker, 4)
        now = 200L
        var completed = false
        reading.next(book, null, 4) { completed = true }
        assertTrue(completed)
        reading.position = reading.position.moveTo(1, 4)
        now = 500L
        reading.flush(tracker, 4)
        yield()

        assertEquals(500L, sessions.single().endedAtEpochMillis)
        assertEquals(2, sessions.single().toPage)
    }

    private fun reopen(position: PdfReaderPosition): Int = initialPdfPageIndex(
        ReaderProgressSnapshot("pdf", LocatorType.PAGE, page = position.pageIndex, isFinished = position.isFinished),
        pageCount = 4,
        openMode = ReaderOpenMode.Default,
    )
}

private class PdfProgressStore : ReaderSessionStore {
    override val isHydratedFlow = MutableStateFlow(true)
    override val progressByItemIdFlow = MutableStateFlow(emptyMap<String, ReaderProgressSnapshot>())
    override val sessionByItemIdFlow = MutableStateFlow(emptyMap<String, ReaderSessionSnapshot>())

    override fun getProgress(item: ReadableItem) = progressByItemIdFlow.value[item.id]

    override fun saveProgress(
        item: ReadableItem,
        locator: ReaderLocator,
        isFinished: Boolean,
        isExplicitUnreadReset: Boolean,
        syncState: SyncState,
        pageCount: Int?,
        updatedAtEpochMillis: Long,
    ) {
        val snapshot = ReaderProgressSnapshot(item.id, locator.locatorType, page = locator.page, syncState = syncState)
        progressByItemIdFlow.value = mapOf(item.id to snapshot)
    }

    override fun clearItem(itemId: String) {
        progressByItemIdFlow.value = progressByItemIdFlow.value - itemId
    }

    override fun clearProgress(itemId: String) = clearItem(itemId)
    override fun restoreItem(itemId: String) = Unit
    override fun getSession(item: ReadableItem): ReaderSessionSnapshot? = null
    override fun updateSession(itemId: String, pageCount: Int?, preferences: Map<String, String>) = Unit
    override suspend fun replaceProgressIfCurrent(expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?) = false
}
