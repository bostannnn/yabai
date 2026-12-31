package com.example.unifiedreader.feature.reader.comics

import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.SaverScope
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderOpenFailure
import com.example.unifiedreader.feature.reader.core.ReaderOpenStatus
import com.example.unifiedreader.feature.reader.core.ReaderOpeningStep
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ComicsReaderStateTest {
    @Test
    fun `a saved comic turn cannot overwrite a pulled page or reappear after removal`() = runTest {
        val item = comicItem()
        val store = TestReaderSessionStore(isHydrated = true)
        val adapter = comicsSessionAdapter(store, backgroundScope)
        val state = comicsReaderState()
        state.persistProgress(adapter, item, null)
        assertEquals(null, store.getProgress(item))
        state.onPageSettled(2)
        state.persistProgress(adapter, item, null)
        assertEquals(SyncState.DIRTY, store.getProgress(item)?.syncState)
        store.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 4), syncState = SyncState.CLEAN)
        state.persistProgress(adapter, item, null)
        assertEquals(4, store.getProgress(item)?.page)
        store.clearItem(item.id)
        state.persistProgress(adapter, item, null)
        assertEquals(null, store.getProgress(item))
        restoreState(saveState(state)).persistProgress(adapter, item, null)
        assertEquals(null, store.getProgress(item))
        state.onPageSettled(3)
        restoreState(saveState(state)).persistProgress(adapter, item, null)
        assertEquals(3, store.getProgress(item)?.page)
    }

    @Test
    fun `splitting a saved spread retains the exact page after rotation and metadata reflow`() {
        val pages = List(6) { ComicPageSpec("p$it", it, "Page $it") }
        for (direction in ComicReadingDirection.entries) {
            val paired = buildComicPageSpreads(pages, direction, true, emptyMap())
            val single = buildComicPageSpreads(pages, direction, false, emptyMap())
            val reflow = buildComicPageSpreads(pages, direction, true, mapOf("p4" to ComicPageMetadata(200, 100)))
            for (plan in listOf(single, reflow)) {
                val state = comicsReaderState(initialPage = 4, initialReadingDirection = direction)
                val position = paired[paired.resumeSpreadIndex(state)].settledReadingPosition(4, pages.size)
                state.onPageSettled(position.pageIndex, position.resumeAnchorPage, position.segment)
                assertEquals(3, state.resumeAnchorPage)
                val restored = restoreState(saveState(state))
                val spread = plan[plan.resumeSpreadIndex(restored)]
                val settled = spread.settledReadingPosition(restored.currentPage, pages.size)
                restored.onPageSettled(settled.pageIndex, settled.resumeAnchorPage, settled.segment)
                val savedAgain = restoreState(saveState(restored))
                assertEquals(direction.name, 4, savedAgain.currentPage)
                assertEquals(4, savedAgain.resumeAnchorPage)
            }
        }
    }

    @Test
    fun `reselecting the final thumbnail or either page keeps last page progress and the pair anchor`() {
        val pages = List(5) { ComicPageSpec("p$it", it, "Page $it") }
        for (direction in ComicReadingDirection.entries) {
            val spreads = buildComicPageSpreads(pages, direction, true, emptyMap())
            val state = comicsReaderState(initialPage = 4, pageCount = pages.size, initialReadingDirection = direction)
            for (page in listOf(spreads.last().resumePageIndex, 4, 3)) {
                state.goToComicPage(page, spreads, pages.size)
                assertEquals(4, state.currentPage)
                assertEquals(3, state.resumeAnchorPage)
                assertTrue(state.isFinished(pages.size))
            }
            state.goToComicPage(2, spreads, pages.size)
            assertEquals(2, state.currentPage)
            assertEquals(1, state.resumeAnchorPage)
            assertFalse(state.isFinished(pages.size))
        }
    }

    @Test
    fun `page turn style defaults to slide`() {
        val state = comicsReaderState()

        assertEquals(PageTurnStyle.Slide, state.pageTurnStyle)
    }

    @Test
    fun `fit mode labels describe viewport behavior`() {
        assertEquals("Fit screen", ComicPageFitMode.FitPage.label)
        assertEquals("Fit width", ComicPageFitMode.FitWidth.label)
        assertEquals("Fit height", ComicPageFitMode.FitHeight.label)
    }

    @Test
    fun `pages still coming keep the opening, a missing file is a failure`() {
        val downloaded = ReadableItem(
            id = "item-42",
            libraryId = "library-1",
            sourceType = SourceType.KAVITA,
            title = "Private Comic",
            format = FormatType.CBZ,
        )
        val local = downloaded.copy(id = "local-1", sourceType = SourceType.LOCAL)
        fun diagnostic(kind: ComicPagesUnavailableKind) = ComicPagesUnavailableDiagnostic(title = "t", detail = "d", kind = kind)

        assertEquals(ReaderOpenStatus.Opening(ReaderOpeningStep.Opening), diagnostic(ComicPagesUnavailableKind.Loading).openStatus(downloaded))
        assertEquals(ReaderOpenStatus.Failed(ReaderOpenFailure.DownloadGone), diagnostic(ComicPagesUnavailableKind.FileGone).openStatus(downloaded))
        assertEquals(ReaderOpenStatus.Failed(ReaderOpenFailure.LocalFileGone), diagnostic(ComicPagesUnavailableKind.FileGone).openStatus(local))
        assertEquals(ReaderOpenStatus.Failed(ReaderOpenFailure.NoComicPages), diagnostic(ComicPagesUnavailableKind.NoPages).openStatus(downloaded))
        assertEquals(
            ReaderOpenStatus.Failed(ReaderOpenFailure.ServerNotConnected(SourceType.KAVITA)),
            diagnostic(ComicPagesUnavailableKind.NotConnected).openStatus(downloaded),
        )
        assertEquals(ReaderOpenStatus.Failed(ReaderOpenFailure.Unknown), ComicPagesUnavailableDiagnostic("t", "d").openStatus(local))
    }

    @Test
    fun `page settle keeps visible page and normalizes resume anchor`() {
        val state = comicsReaderState(
            initialSpreadMode = ComicSpreadMode.Double,
        )

        state.onPageSettled(
            pageIndex = 2,
            resumeAnchorPage = 1,
            segment = null,
        )

        assertEquals(2, state.currentPage)
        assertEquals(1, state.resumeAnchorPage)
    }

    @Test
    fun `restoring page also restores resume anchor when no explicit anchor exists`() {
        val state = comicsReaderState(
            initialSpreadMode = ComicSpreadMode.Double,
        )

        assertTrue(state.restorePageIfUnchanged(4))
        assertEquals(4, state.currentPage)
        assertEquals(4, state.resumeAnchorPage)
    }

    @Test
    fun `restoring a newer page after the first settle moves the anchor the pager follows`() {
        val state = comicsReaderState(
            initialPage = 10,
            pageCount = 40,
            initialResumeAnchorPage = 10,
        )
        // The pager's first settle at open, then progress pulled after the reader opened.
        state.onPageSettled(pageIndex = 10, resumeAnchorPage = 10)

        assertTrue(state.restorePageIfUnchanged(30))
        assertEquals(30, state.currentPage)
        assertEquals(30, state.resumeAnchorPage)
    }

    @Test
    fun `restoring the page a webtoon anchor already points at keeps its scroll offset`() {
        val state = comicsReaderState(
            pageCount = 40,
            initialReaderMode = ComicReaderMode.VerticalScroll,
            initialResumeAnchorPage = 5,
            initialResumeScrollOffsetRatio = 0.4f,
        )

        assertTrue(state.restorePageIfUnchanged(5))
        assertEquals(5, state.resumeAnchorPage)
        assertEquals(0.4f, checkNotNull(state.resumeScrollOffsetRatio), 0.0001f)
    }

    @Test
    fun `explicit resume anchor restore happens only once`() {
        val state = comicsReaderState(
            initialPage = 3,
            initialSpreadMode = ComicSpreadMode.Double,
        )

        assertTrue(state.restoreResumeAnchorIfUnchanged(2))
        assertEquals(2, state.resumeAnchorPage)
        assertFalse(state.restoreResumeAnchorIfUnchanged(1))
        assertEquals(2, state.resumeAnchorPage)
    }

    @Test
    fun `switching to vertical scroll reanchors on current page and clears paged resume state`() {
        val state = comicsReaderState(
            initialPage = 2,
            initialSpreadMode = ComicSpreadMode.Double,
            initialResumeAnchorPage = 1,
            initialResumeSegment = ComicPageSegment.Full,
        )

        state.onReaderModeChanged(ComicReaderMode.VerticalScroll)

        assertEquals(ComicReaderMode.VerticalScroll, state.readerMode)
        assertEquals(2, state.resumeAnchorPage)
        assertEquals(null, state.resumeSegment)
        assertEquals(null, state.resumeScrollOffsetRatio)
    }

    @Test
    fun `sync page count preserves current page and anchor when still in range`() {
        val state = comicsReaderState(
            initialPage = 1,
            initialSpreadMode = ComicSpreadMode.Double,
            initialResumeAnchorPage = 1,
        )

        state.onPageSettled(pageIndex = 2, resumeAnchorPage = 2)
        state.syncPageCount(4)

        assertEquals(2, state.currentPage)
        assertEquals(2, state.resumeAnchorPage)
        assertEquals("3 / 4", state.progressLabel)
    }

    @Test
    fun `sync page count clamps current page and anchor when count shrinks`() {
        val state = comicsReaderState(
            initialPage = 4,
            initialSpreadMode = ComicSpreadMode.Double,
            initialResumeAnchorPage = 4,
        )

        state.syncPageCount(3)

        assertEquals(2, state.currentPage)
        assertEquals(2, state.resumeAnchorPage)
        assertEquals("3 / 3", state.progressLabel)
    }

    @Test
    fun `page turn style restore respects explicit user selection`() {
        val state = comicsReaderState()

        assertTrue(state.restorePageTurnStyleIfUnchanged(PageTurnStyle.Curl))
        assertEquals(PageTurnStyle.Curl, state.pageTurnStyle)

        state.onPageTurnStyleChanged(PageTurnStyle.Slide)

        assertFalse(state.restorePageTurnStyleIfUnchanged(PageTurnStyle.Curl))
        assertEquals(PageTurnStyle.Slide, state.pageTurnStyle)
    }

    @Test
    fun `page turn style changes do not rewrite progress or resume state`() {
        val state = comicsReaderState(
            initialPage = 3,
            initialResumeAnchorPage = 2,
            initialResumeSegment = ComicPageSegment.Full,
        )

        state.onPageTurnStyleChanged(PageTurnStyle.Curl)
        state.onPageTurnStyleChanged(PageTurnStyle.Slide)

        assertEquals(3, state.currentPage)
        assertEquals(2, state.resumeAnchorPage)
        assertEquals(ComicPageSegment.Full, state.resumeSegment)
        assertEquals(null, state.resumeScrollOffsetRatio)
    }

    @Test
    fun `Finish survives saves and scrolling on the last page until the reader changes pages`() {
        val state = comicsReaderState(initialReaderMode = ComicReaderMode.VerticalScroll)
        state.onContinuousPositionSettled(5, 0f)
        assertFalse(state.isFinished(6))
        state.finishBook()
        assertTrue(state.isFinished(6))
        assertEquals(ContinuousStripEndOffsetRatio, state.resumeScrollOffsetRatio)
        state.onContinuousPositionSettled(5, 0.3f)
        val restored = restoreState(saveState(state))
        restored.onContinuousRestoreLanded(4, 0f)
        assertEquals(5, restored.currentPage)
        assertTrue(restored.isFinished(6))
        assertEquals(ContinuousStripEndOffsetRatio, restored.savedScrollOffsetRatio)
        assertFalse(restored.restorePageIfUnchanged(2))

        restored.onContinuousPositionSettled(4, 0.9f)
        assertFalse(restored.isFinished(6))
        restored.onContinuousPositionSettled(5, 0f)
        assertFalse(restored.isFinished(6))
        assertEquals(0f, restored.savedScrollOffsetRatio)
    }

    @Test
    fun `state saver restores page turn style and old payloads default to slide`() {
        val state = comicsReaderState()
        state.onPageTurnStyleChanged(PageTurnStyle.Curl)
        val saved = saveState(state)

        val restored = restoreState(saved)
        assertEquals(PageTurnStyle.Curl, restored.pageTurnStyle)

        val restoredOldPayload = restoreState(saved.take(19))
        assertEquals(PageTurnStyle.Slide, restoredOldPayload.pageTurnStyle)
    }
}

private fun comicsReaderState(
    initialPage: Int = 0,
    pageCount: Int = 6,
    initialReaderMode: ComicReaderMode = ComicReaderMode.Paged,
    initialReadingDirection: ComicReadingDirection = ComicReadingDirection.LTR,
    initialPageFitMode: ComicPageFitMode = ComicPageFitMode.FitPage,
    initialSpreadMode: ComicSpreadMode = ComicSpreadMode.Auto,
    initialPageTurnStyle: PageTurnStyle = PageTurnStyle.Slide,
    initialSplitWidePages: Boolean = false,
    initialResumeAnchorPage: Int? = null,
    initialResumeSegment: ComicPageSegment? = null,
    initialResumeScrollOffsetRatio: Float? = null,
): ComicsReaderState = ComicsReaderState(
    initialPage = initialPage,
    pageCount = pageCount,
    initialReaderMode = initialReaderMode,
    initialReadingDirection = initialReadingDirection,
    initialPageFitMode = initialPageFitMode,
    initialSpreadMode = initialSpreadMode,
    initialPageTurnStyle = initialPageTurnStyle,
    initialSplitWidePages = initialSplitWidePages,
    initialResumeAnchorPage = initialResumeAnchorPage,
    initialResumeSegment = initialResumeSegment,
    initialResumeScrollOffsetRatio = initialResumeScrollOffsetRatio,
)

@Suppress("UNCHECKED_CAST")
private fun stateSaver(): Saver<ComicsReaderState, Any> =
    ComicsReaderState.saver(pageCount = 6) as Saver<ComicsReaderState, Any>

private fun saveState(
    state: ComicsReaderState,
): List<Any?> {
    val saved = with(stateSaver()) {
        AlwaysSaveableSaverScope.save(state)
    }
    return saved as? List<Any?> ?: error("Expected list state")
}

private fun restoreState(
    saved: List<Any?>,
): ComicsReaderState = stateSaver().restore(saved) ?: error("Expected restored state")

private object AlwaysSaveableSaverScope : SaverScope {
    override fun canBeSaved(
        value: Any,
    ): Boolean = true
}
