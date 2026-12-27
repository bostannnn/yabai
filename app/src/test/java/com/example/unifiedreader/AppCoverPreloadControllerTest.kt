package com.example.unifiedreader

import android.net.Uri
import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.covers.VisibleLibraryCoverRegistry
import com.example.unifiedreader.feature.settings.CoverPreloadSummary
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AppCoverPreloadControllerTest {
    @Test
    @OptIn(ExperimentalCoroutinesApi::class)
    fun `cancelling before dispatch and during a download leaves preload idle and restartable`() = runTest {
        val source = SourceType.KAVITA
        val dataSource = object : KavitaCoverDataSource by FakeKavitaCoverRepository() {
            override suspend fun getCoverUri(item: ReadableItem, variant: LibraryCoverImageVariant): Uri? =
                awaitCancellation()
        }
        val preloader = RemoteCoverPreloader(
            coverDataSources = mapOf(source to dataSource),
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy().apply { markReachable(source) },
            appDispatchers = AppDispatchers(io = StandardTestDispatcher(testScheduler)),
        )
        val controller = AppCoverPreloadController(
            remoteCoverPreloader = preloader,
            remoteCoverController = RemoteCoverController(
                coverDataSources = mapOf(source to dataSource),
                coverAccess = emptyMap(),
                visibleLibraryCoverRegistry = VisibleLibraryCoverRegistry(),
                applicationScope = backgroundScope,
            ),
        )
        var state = AppUiState(items = listOf(kavitaIssue("Journey", "1", "Journey")))
        val update: AppUiStateUpdater = { change -> state = change(state) }

        controller.preloadCovers(source, { state }, update, this)
        controller.cancelPreload(source, update)
        runCurrent()
        val early = state.connection(source).coverPreload
        assertFalse(early.isRunning)
        assertFalse(early.isError)
        assertEquals("Cover preload cancelled.", early.message)

        controller.preloadCovers(source, { state }, update, this)
        runCurrent()
        val running = state.connection(source).coverPreload
        assertTrue(running.isRunning)
        assertTrue(running.progressLabel.orEmpty().startsWith("0 / "))
        controller.cancelPreload(source, update)
        runCurrent()
        val cancelled = state.connection(source).coverPreload
        assertFalse(cancelled.isRunning)
        assertFalse(cancelled.isError)
        assertEquals(running.progressFraction, cancelled.progressFraction)
        assertTrue(cancelled.message.orEmpty().startsWith("Cover preload cancelled at 0 of "))
    }

    @Test
    fun `a skipped preload does not replace the offline message with an empty result`() {
        assertNull(RemoteCoverPreloadResult(totalCount = 5, succeededCount = 0).toPreloadSummary())
    }

    @Test
    fun `the failure count includes distinct titles beyond the preview limit`() {
        val failures = (1..12).flatMap { number ->
            val item = kavitaIssue("Journey", number.toString(), "Issue $number")
            listOf(LibraryCoverImageVariant.Grid, LibraryCoverImageVariant.GridLarge).map {
                RemoteCoverPreloadFailure(item, it, "Unavailable")
            }
        }
        assertEquals(8, failures.toFailureUiItems().size)
        val result = RemoteCoverPreloadResult(30, 6, failures)
        assertEquals(CoverPreloadSummary(6, 30, 12), result.toPreloadSummary())
    }

    @Test
    fun `cover preload failures are grouped by issue with comic identity`() {
        val issue = kavitaIssue(
            title = "Golden Age",
            issueNumber = "1",
            issueTitle = "Golden Age",
        )

        val failures = listOf(
            RemoteCoverPreloadFailure(
                item = issue,
                variant = LibraryCoverImageVariant.Grid,
                reason = """{"title":"Not Found","status":404}""",
            ),
            RemoteCoverPreloadFailure(
                item = issue,
                variant = LibraryCoverImageVariant.GridLarge,
                reason = """{"title":"Not Found","status":404}""",
            ),
        ).toFailureUiItems()

        assertEquals(1, failures.size)
        assertEquals("Best of Archie Americana (2017) - Issue 1 - Golden Age", failures.single().title)
        assertEquals("2 variants (Grid, GridLarge)", failures.single().variant)
        assertEquals("404 Not Found", failures.single().reason)
    }

    @Test
    fun `pending cover preload retries are grouped by issue`() {
        val issue = kavitaIssue(
            title = "Silver Age",
            issueNumber = "2",
            issueTitle = "Silver Age",
        )

        val pending = listOf(
            RemoteCoverPreloadTarget(issue, LibraryCoverImageVariant.ShelfPreview),
            RemoteCoverPreloadTarget(issue, LibraryCoverImageVariant.Grid),
            RemoteCoverPreloadTarget(issue, LibraryCoverImageVariant.GridLarge),
            RemoteCoverPreloadTarget(issue, LibraryCoverImageVariant.GridExtraLarge),
        ).toPendingFailureUiItems()

        assertEquals(1, pending.size)
        assertEquals("Best of Archie Americana (2017) - Issue 2 - Silver Age", pending.single().title)
        assertEquals("4 variants (ShelfPreview, Grid, GridLarge, ...)", pending.single().variant)
        assertEquals("Retry pending.", pending.single().reason)
    }

    private fun kavitaIssue(
        title: String,
        issueNumber: String,
        issueTitle: String,
    ): ReadableItem = ReadableItem(
        id = "kavita:item:$issueNumber",
        sourceType = SourceType.KAVITA,
        libraryId = "kavita:library:4",
        remoteId = issueNumber,
        remoteFileType = "2738",
        title = title,
        format = FormatType.CBZ,
        comicMetadata = ComicMetadata(
            series = "Best of Archie Americana (2017)",
            issueTitle = issueTitle,
            issueNumber = issueNumber,
        ),
    )
}
