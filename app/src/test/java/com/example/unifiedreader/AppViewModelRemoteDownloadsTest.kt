package com.example.unifiedreader

import org.junit.Assert.assertNull
import android.os.Looper
import androidx.lifecycle.viewModelScope
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.downloads.DownloadEntry
import com.example.unifiedreader.feature.downloads.DownloadEntryStatus
import com.example.unifiedreader.feature.downloads.RemoteItemDownloadDataSource
import com.example.unifiedreader.feature.library.LibraryScrollPosition
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class AppViewModelRemoteDownloadsTest {
    @Test
    fun `one finished download updates its series and cache without listing other books`() {
        val existing = sampleItem(id = "already:stored", format = FormatType.EPUB)
        val issue = sampleItem(id = "chapter:1", format = FormatType.CBZ).copy(remoteFileType = "series-7")
        val books = listOf(existing, issue)
        val cache = InMemoryRemoteItemLocalStateCache()
        val files = FakeRemoteDownloadDataSource(SourceType.KAVITA, mutableSetOf(existing.id))
        val downloads = object : RemoteItemDownloadDataSource by files {
            var scans = 0
            var otherChecks = 0

            override fun storedDocumentUri(item: ReadableItem): android.net.Uri? {
                if (item.id != issue.id) otherChecks++
                return files.storedDocumentUri(item)
            }

            override suspend fun storedDocumentItemIds(items: List<ReadableItem>): Set<String> {
                scans++
                return files.storedDocumentItemIds(items)
            }
        }
        val viewModel = createViewModel(
            sampleItems = books,
            remoteDownloadDataSources = listOf(downloads),
            remoteItemLocalStateCache = cache,
        )
        try {
            waitForUiState {
                existing.id in viewModel.uiState.downloadedRemoteItemIds && !viewModel.uiState.isRemoteItemLocalStateRefreshing
            }
            val scans = downloads.scans
            val otherChecks = downloads.otherChecks
            assertTrue(scans > 0)
            val seriesId = seriesContainerId(issue.sourceType, checkNotNull(issue.seriesGroupKey()))
            viewModel.onDownloadRemoteItem(issue)
            waitForUiState { issue.id in viewModel.uiState.downloadedRemoteItemIds }

            assertEquals(scans, downloads.scans)
            assertEquals(otherChecks, downloads.otherChecks)
            assertEquals(setOf(existing.id, issue.id), viewModel.uiState.downloadedRemoteItemIds)
            assertTrue(seriesId in viewModel.uiState.locallyAvailableRemoteItemIds)
            assertEquals(viewModel.uiState.downloadedRemoteItemIds, cache.load(books)?.downloadedItemIds)
        } finally {
            clearViewModel(viewModel)
        }
    }

    @Test
    fun `browse library from downloads leaves a series without losing the source or catalog position`() {
        val issue = sampleItem(format = FormatType.CBZ).copy(
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Island Notes", issueNumber = "1"),
        )
        val routes = FakeAppActiveRouteStore()
        val viewModel = createViewModel(sampleItems = listOf(issue), activeRouteStore = routes)
        val root = viewModel.uiState.libraryBrowseContextKey
        val position = LibraryScrollPosition(index = 0, offset = 48)
        viewModel.onLibraryScrollPositionChanged(root, position)
        viewModel.onItemSelected(viewModel.uiState.visibleItems.single())
        assertTrue(viewModel.uiState.isSeriesBrowseActive)

        viewModel.showDownloadsSheet()
        viewModel.hideDownloadsSheet()
        assertTrue(viewModel.uiState.isSeriesBrowseActive)
        viewModel.openLibrarySource(viewModel.uiState.selectedSource)

        assertEquals(TopLevelDestination.Library, viewModel.uiState.topLevel)
        assertEquals(SourceType.KAVITA, viewModel.uiState.selectedSource)
        assertEquals(root, viewModel.uiState.libraryBrowseContextKey)
        assertEquals(position, viewModel.libraryScrollPositionFor(root))
        assertTrue(viewModel.uiState.visibleItems.single().isSeriesContainer())
        assertEquals(true, routes.snapshot?.selectedSeriesKeys?.isEmpty())
    }

    @Test
    fun `download grimmory item marks it local and enables location filter`() {
        val remoteBook = sampleItem(
            id = "grimmory-epub",
            title = "Remote Book",
            format = FormatType.EPUB,
        ).copy(
            sourceType = SourceType.GRIMMORY,
            libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books"),
            remoteId = "grimmory-epub",
        )
        val grimmoryContentRepository = FakeGrimmoryContentRepository()
        val viewModel = createViewModel(
            sampleItems = listOf(remoteBook),
            grimmoryContentRepository = grimmoryContentRepository,
        )
        viewModel.onSourceSelected(SourceType.GRIMMORY)

        viewModel.onDownloadRemoteItem(remoteBook)
        waitForUiState {
            remoteBook.id in viewModel.uiState.downloadedRemoteItemIds
        }

        assertEquals(setOf(remoteBook.id), viewModel.uiState.downloadedRemoteItemIds)
        assertEquals(
            listOf(LibraryFileLocation.LOCAL),
            viewModel.uiState.selectedLibraryFilterFacets.fileLocations,
        )
        viewModel.onLibraryFiltersChanged(
            LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL)),
        )
        assertEquals(listOf(remoteBook), viewModel.uiState.visibleItems)
    }

    @Test
    fun `download from a source nothing has reached yet checks the source and starts`() {
        val remoteBook = sampleItem(
            id = "grimmory-epub",
            title = "Remote Book",
            format = FormatType.EPUB,
        ).copy(
            sourceType = SourceType.GRIMMORY,
            libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books"),
            remoteId = "grimmory-epub",
        )
        // A cold start: no sync has run, so Grimmory is neither online nor offline yet.
        val healthCheck = CountingOnlineHealthCheck(SourceType.GRIMMORY)
        val viewModel = createViewModel(
            sampleItems = listOf(remoteBook),
            remoteSourceConnectivityPolicy = RemoteSourceConnectivityPolicy(),
            remoteSourceHealthChecks = listOf(healthCheck),
        )
        viewModel.onSourceSelected(SourceType.GRIMMORY)

        viewModel.onDownloadRemoteItem(remoteBook)
        waitForUiState {
            remoteBook.id in viewModel.uiState.downloadedRemoteItemIds &&
                viewModel.downloadsSnapshot.entries.map(DownloadEntry::status) == listOf(DownloadEntryStatus.Completed)
        }

        assertEquals(1, healthCheck.callCount)
    }

    @Test
    fun `download again marks the item downloaded while its first download is still listed`() {
        val remoteBook = sampleItem(
            id = "grimmory-epub",
            title = "Remote Book",
            format = FormatType.EPUB,
        ).copy(
            sourceType = SourceType.GRIMMORY,
            libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books"),
            remoteId = "grimmory-epub",
        )
        val viewModel = createViewModel(
            sampleItems = listOf(remoteBook),
            grimmoryContentRepository = FakeGrimmoryContentRepository(),
        )
        viewModel.onSourceSelected(SourceType.GRIMMORY)
        viewModel.onDownloadRemoteItem(remoteBook)
        waitForUiState { remoteBook.id in viewModel.uiState.downloadedRemoteItemIds }

        // The reader's "Download again": the file goes and a second download brings it back,
        // while the first one stays in the Downloads list with the same item.
        val replacement = viewModel.viewModelScope.async { viewModel.onDownloadAgain(remoteBook) }
        waitForUiState {
            replacement.isCompleted &&
                viewModel.downloadsSnapshot.entries.count { entry -> entry.status == DownloadEntryStatus.Completed } == 2 &&
                remoteBook.id in viewModel.uiState.downloadedRemoteItemIds
        }
        assertTrue(runBlocking { replacement.await() })
        clearViewModel(viewModel)
    }

    @Test
    fun `download grimmory failure is recorded in downloads snapshot`() {
        val remoteBook = sampleItem(
            id = "grimmory-epub",
            title = "Remote Book",
            format = FormatType.EPUB,
        ).copy(
            sourceType = SourceType.GRIMMORY,
            libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books"),
            remoteId = "grimmory-epub",
        )
        val viewModel = createViewModel(
            sampleItems = listOf(remoteBook),
            grimmoryContentRepository = FakeGrimmoryContentRepository(
                downloadFailure = IllegalStateException("Disk full"),
            ),
        )
        viewModel.onSourceSelected(SourceType.GRIMMORY)

        viewModel.onDownloadRemoteItem(remoteBook)
        val expectedMessage = "Disk full"
        waitForUiState {
            viewModel.downloadsSnapshot.failedEntries.singleOrNull()?.errorMessage == expectedMessage
        }

        assertEquals(DownloadEntryStatus.Failed, viewModel.downloadsSnapshot.failedEntries.single().status)
        assertEquals(expectedMessage, viewModel.downloadsSnapshot.failedEntries.single().errorMessage)
    }

    @Test
    fun `remove failed download clears it from downloads snapshot`() {
        val remoteBook = sampleItem(
            id = "grimmory-epub",
            title = "Remote Book",
            format = FormatType.EPUB,
        ).copy(
            sourceType = SourceType.GRIMMORY,
            libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books"),
            remoteId = "grimmory-epub",
        )
        val viewModel = createViewModel(
            sampleItems = listOf(remoteBook),
            grimmoryContentRepository = FakeGrimmoryContentRepository(
                downloadFailure = IllegalStateException("Disk full"),
            ),
        )
        viewModel.onSourceSelected(SourceType.GRIMMORY)

        viewModel.onDownloadRemoteItem(remoteBook)
        waitForUiState {
            viewModel.downloadsSnapshot.failedEntries.singleOrNull()?.errorMessage == "Disk full"
        }

        val failedEntryId = viewModel.downloadsSnapshot.failedEntries.single().id
        viewModel.removeDownload(failedEntryId)
        waitForUiState {
            viewModel.downloadsSnapshot.entries.isEmpty()
        }

        assertTrue(viewModel.downloadsSnapshot.failedEntries.isEmpty())
        assertTrue(viewModel.downloadsSnapshot.entries.isEmpty())
    }

    @Test
    fun `download grimmory success remains successful when progress sync fails`() {
        val remoteBook = sampleItem(
            id = "grimmory-epub",
            title = "Remote Book",
            format = FormatType.EPUB,
        ).copy(
            sourceType = SourceType.GRIMMORY,
            libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books"),
            remoteId = "grimmory-epub",
        )
        val viewModel = createViewModel(
            sampleItems = listOf(remoteBook),
            grimmoryContentRepository = FakeGrimmoryContentRepository(),
            sourceProgressSyncs = listOf(FailingSourceProgressSync(sourceType = SourceType.GRIMMORY)),
        )
        viewModel.onSourceSelected(SourceType.GRIMMORY)

        viewModel.onDownloadRemoteItem(remoteBook)
        waitForUiState {
            remoteBook.id in viewModel.uiState.downloadedRemoteItemIds
        }

        assertEquals(setOf(remoteBook.id), viewModel.uiState.downloadedRemoteItemIds)
    }

    @Test
    fun `download kavita item marks it local and enables location filter`() {
        val remoteComic = sampleItem(
            id = "kavita-cbz",
            title = "Remote Comic",
            format = FormatType.CBZ,
        ).copy(
            sourceType = SourceType.KAVITA,
            libraryId = SourceType.KAVITA.remoteLibraryId("kavita-comics"),
            remoteId = "chapter-1",
        )
        val kavitaDownloadDataSource = FakeRemoteDownloadDataSource(SourceType.KAVITA)
        val viewModel = createViewModel(
            sampleItems = listOf(remoteComic),
            remoteDownloadDataSources = listOf(
                FakeGrimmoryContentRepository(),
                kavitaDownloadDataSource,
            ),
        )
        viewModel.onSourceSelected(SourceType.KAVITA)

        viewModel.onDownloadRemoteItem(remoteComic)
        waitForUiState {
            remoteComic.id in viewModel.uiState.downloadedRemoteItemIds
        }

        assertTrue(remoteComic.id in viewModel.uiState.downloadedRemoteItemIds)
        assertTrue(remoteComic.id in viewModel.uiState.locallyAvailableRemoteItemIds)
        viewModel.onLibraryFiltersChanged(
            LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL)),
        )
        assertEquals(1, viewModel.uiState.visibleItems.size)
        assertTrue(
            viewModel.uiState.visibleItems.single().sourceType == SourceType.KAVITA &&
                viewModel.uiState.visibleItems.single().isSeriesContainer(),
        )
    }

    @Test
    fun `download kavita series container downloads all child issues and marks series local`() {
        val firstIssue = sampleItem(
            id = "chapter-1",
            title = "Akira 001",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-1",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 1"),
        )
        val secondIssue = sampleItem(
            id = "chapter-2",
            title = "Akira 002",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-2",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 2"),
        )
        val kavitaDownloadDataSource = FakeRemoteDownloadDataSource(SourceType.KAVITA)
        val viewModel = createViewModel(
            sampleItems = listOf(firstIssue, secondIssue),
            remoteDownloadDataSources = listOf(
                FakeGrimmoryContentRepository(),
                kavitaDownloadDataSource,
            ),
        )
        val seriesItem = viewModel.uiState.visibleItems.single()

        viewModel.onDownloadRemoteItem(seriesItem)
        waitForUiState {
            viewModel.uiState.downloadedRemoteItemIds == setOf(firstIssue.id, secondIssue.id)
        }

        assertEquals(
            setOf(firstIssue.id, secondIssue.id),
            viewModel.uiState.downloadedRemoteItemIds,
        )
        assertEquals(
            setOf(firstIssue.id, secondIssue.id, seriesItem.id),
            viewModel.uiState.locallyAvailableRemoteItemIds,
        )
        assertTrue(seriesItem.id !in viewModel.uiState.remoteDownloadActionAvailability.downloadableItemIds)
        assertTrue(seriesItem.id in viewModel.uiState.remoteDownloadActionAvailability.deletableDownloadedItemIds)

        viewModel.onLibraryFiltersChanged(
            LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL)),
        )

        assertEquals(1, viewModel.uiState.visibleItems.size)
        assertEquals(seriesItem.id, viewModel.uiState.visibleItems.single().id)
    }

    @Test
    fun `download selected kavita issues enqueues one batch and marks all local`() {
        val firstIssue = sampleItem(
            id = "chapter-1",
            title = "Akira 001",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-1",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 1"),
        )
        val secondIssue = sampleItem(
            id = "chapter-2",
            title = "Akira 002",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-2",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 2"),
        )
        val viewModel = createViewModel(
            sampleItems = listOf(firstIssue, secondIssue),
            remoteDownloadDataSources = listOf(
                FakeGrimmoryContentRepository(),
                FakeRemoteDownloadDataSource(SourceType.KAVITA),
            ),
        )
        val seriesItem = viewModel.uiState.visibleItems.single()

        viewModel.onDownloadRemoteItems(listOf(firstIssue, secondIssue))
        waitForUiState {
            viewModel.uiState.downloadedRemoteItemIds.containsAll(listOf(firstIssue.id, secondIssue.id))
        }

        val entry = viewModel.downloadsSnapshot.completedEntries.single()
        assertEquals(2, entry.totalItemCount)
        assertEquals("2 selected items", entry.selectedItemTitle)
        assertEquals(setOf(firstIssue.id, secondIssue.id), viewModel.uiState.downloadedRemoteItemIds)
        assertEquals(
            setOf(firstIssue.id, secondIssue.id, seriesItem.id),
            viewModel.uiState.locallyAvailableRemoteItemIds,
        )
    }

    @Test
    fun `partially downloaded kavita series stays local but still exposes series download action`() {
        val firstIssue = sampleItem(
            id = "chapter-1",
            title = "Akira 001",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-1",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 1"),
        )
        val secondIssue = sampleItem(
            id = "chapter-2",
            title = "Akira 002",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-2",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 2"),
        )
        val viewModel = createViewModel(
            sampleItems = listOf(firstIssue, secondIssue),
            remoteDownloadDataSources = listOf(
                FakeGrimmoryContentRepository(),
                FakeRemoteDownloadDataSource(
                    sourceType = SourceType.KAVITA,
                    storedItemIds = mutableSetOf(firstIssue.id),
                ),
            ),
        )
        val seriesItem = viewModel.uiState.visibleItems.single()

        assertEquals(setOf(firstIssue.id), viewModel.uiState.downloadedRemoteItemIds)
        assertEquals(
            setOf(firstIssue.id, seriesItem.id),
            viewModel.uiState.locallyAvailableRemoteItemIds,
        )
        assertTrue(seriesItem.id in viewModel.uiState.remoteDownloadActionAvailability.downloadableItemIds)
        assertTrue(seriesItem.id in viewModel.uiState.remoteDownloadActionAvailability.deletableDownloadedItemIds)

        viewModel.onLibraryFiltersChanged(
            LibraryFilterState(fileLocations = setOf(LibraryFileLocation.LOCAL)),
        )

        assertEquals(listOf(seriesItem), viewModel.uiState.visibleItems)
    }

    @Test
    fun `partially downloaded kavita series reports already local and failed downloads separately`() {
        val firstIssue = sampleItem(
            id = "chapter-1",
            title = "Akira 001",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-1",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 1"),
        )
        val secondIssue = sampleItem(
            id = "chapter-2",
            title = "Akira 002",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-2",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 2"),
        )
        val viewModel = createViewModel(
            sampleItems = listOf(firstIssue, secondIssue),
            remoteDownloadDataSources = listOf(
                FakeGrimmoryContentRepository(),
                FakeRemoteDownloadDataSource(
                    sourceType = SourceType.KAVITA,
                    storedItemIds = mutableSetOf(firstIssue.id),
                    failingItemIds = setOf(secondIssue.id),
                ),
            ),
        )
        waitForUiState {
            viewModel.uiState.visibleItems.size == 1
        }
        val seriesItem = viewModel.uiState.visibleItems.single()

        viewModel.onDownloadRemoteItem(seriesItem)
        shadowOf(Looper.getMainLooper()).idle()
        waitForUiState {
            viewModel.downloadsSnapshot.failedEntries.singleOrNull()?.status == DownloadEntryStatus.Failed
        }

        assertEquals(setOf(firstIssue.id), viewModel.uiState.downloadedRemoteItemIds)
        assertEquals(DownloadEntryStatus.Failed, viewModel.downloadsSnapshot.failedEntries.single().status)
        assertEquals(
            "Unable to download Akira: Issue 2.",
            viewModel.downloadsSnapshot.failedEntries.single().errorMessage,
        )
    }

    @Test
    fun `remove failed partial series download clears downloaded local state`() {
        val firstIssue = sampleItem(
            id = "chapter-1",
            title = "Akira 001",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-1",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 1"),
        )
        val secondIssue = sampleItem(
            id = "chapter-2",
            title = "Akira 002",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-2",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 2"),
        )
        val viewModel = createViewModel(
            sampleItems = listOf(firstIssue, secondIssue),
            remoteDownloadDataSources = listOf(
                FakeGrimmoryContentRepository(),
                FakeRemoteDownloadDataSource(
                    sourceType = SourceType.KAVITA,
                    failingItemIds = setOf(secondIssue.id),
                ),
            ),
        )
        val seriesItem = viewModel.uiState.visibleItems.single()

        viewModel.onDownloadRemoteItem(seriesItem)
        waitForUiState {
            viewModel.downloadsSnapshot.failedEntries.singleOrNull()?.errorMessage == "Unable to download Akira: Issue 2."
        }

        assertEquals(setOf(firstIssue.id), viewModel.uiState.downloadedRemoteItemIds)
        assertEquals(
            setOf(firstIssue.id, seriesItem.id),
            viewModel.uiState.locallyAvailableRemoteItemIds,
        )

        val failedEntryId = viewModel.downloadsSnapshot.failedEntries.single().id
        viewModel.removeDownload(failedEntryId)
        waitForUiState {
            viewModel.downloadsSnapshot.entries.isEmpty() &&
                viewModel.uiState.downloadedRemoteItemIds.isEmpty() &&
                viewModel.uiState.locallyAvailableRemoteItemIds.isEmpty()
        }

        assertTrue(viewModel.downloadsSnapshot.entries.isEmpty())
        assertTrue(viewModel.uiState.downloadedRemoteItemIds.isEmpty())
        assertTrue(viewModel.uiState.locallyAvailableRemoteItemIds.isEmpty())
    }

    @Test
    fun `series download tracks root and child ids and blocks duplicate child request`() = runBlocking {
        val firstIssue = sampleItem(
            id = "chapter-1",
            title = "Akira 001",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-1",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 1"),
        )
        val secondIssue = sampleItem(
            id = "chapter-2",
            title = "Akira 002",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-2",
            remoteFileType = "series-7",
            comicMetadata = ComicMetadata(series = "Akira", issueTitle = "Issue 2"),
        )
        val dataSource = BlockingRemoteDownloadDataSource(sourceType = SourceType.KAVITA)
        val viewModel = createViewModel(
            sampleItems = listOf(firstIssue, secondIssue),
            remoteDownloadDataSources = listOf(
                FakeGrimmoryContentRepository(),
                dataSource,
            ),
        )
        val seriesItem = viewModel.uiState.visibleItems.single()

        viewModel.onDownloadRemoteItem(seriesItem)
        waitForUiState { dataSource.hasStartedFirstDownload }

        assertEquals(
            setOf(seriesItem.id, firstIssue.id, secondIssue.id),
            viewModel.uiState.downloadingRemoteItemIds,
        )

        viewModel.onDownloadRemoteItem(firstIssue)
        shadowOf(Looper.getMainLooper()).idle()

        assertEquals(listOf(firstIssue.id), dataSource.startedItemIds())

        dataSource.cancelFirstDownload()
        shadowOf(Looper.getMainLooper()).idle()
    }

    @Test
    fun `download stopped without a user cancel stays queued and shows no error`() = runBlocking {
        val remoteComic = sampleItem(
            id = "chapter-1",
            title = "Akira 001",
            format = FormatType.CBZ,
        ).copy(
            remoteId = "chapter-1",
            sourceType = SourceType.KAVITA,
            libraryId = SourceType.KAVITA.remoteLibraryId("k-comics"),
        )
        val dataSource = BlockingRemoteDownloadDataSource(sourceType = SourceType.KAVITA)
        val viewModel = createViewModel(
            sampleItems = listOf(remoteComic),
            remoteDownloadDataSources = listOf(
                FakeGrimmoryContentRepository(),
                dataSource,
            ),
        )

        viewModel.onDownloadRemoteItem(remoteComic)
        waitForUiState { dataSource.hasStartedFirstDownload }

        // A cancellation the user didn't ask for is Android stopping the work (network lost, time
        // limit, Doze): the entry goes back in the queue for WorkManager's rerun.
        dataSource.cancelFirstDownload()
        shadowOf(Looper.getMainLooper()).idle()

        assertTrue(viewModel.downloadsSnapshot.failedEntries.isEmpty())
        assertTrue(viewModel.downloadsSnapshot.completedEntries.isEmpty())
        assertEquals(
            listOf(DownloadEntryStatus.Queued),
            viewModel.downloadsSnapshot.entries.map(DownloadEntry::status),
        )
    }

    @Test
    fun `delete grimmory local file removes downloaded state`() {
        val remoteBook = sampleItem(
            id = "grimmory-epub",
            title = "Remote Book",
            format = FormatType.EPUB,
        ).copy(
            sourceType = SourceType.GRIMMORY,
            libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books"),
            remoteId = "grimmory-epub",
        )
        val grimmoryContentRepository = FakeGrimmoryContentRepository(
            storedItemIds = mutableSetOf(remoteBook.id),
        )
        val viewModel = createViewModel(
            sampleItems = listOf(remoteBook),
            grimmoryContentRepository = grimmoryContentRepository,
        )
        viewModel.onSourceSelected(SourceType.GRIMMORY)
        waitForUiState { viewModel.uiState.downloadedRemoteItemIds == setOf(remoteBook.id) }

        assertEquals(setOf(remoteBook.id), viewModel.uiState.downloadedRemoteItemIds)

        viewModel.onDeleteRemoteLocalFile(remoteBook)
        assertNull(grimmoryContentRepository.storedDocumentUri(remoteBook))
        waitForUiState { viewModel.uiState.downloadedRemoteItemIds.isEmpty() }

        assertTrue(viewModel.uiState.downloadedRemoteItemIds.isEmpty())
        assertEquals(
            listOf(LibraryFileLocation.SERVER),
            viewModel.uiState.selectedLibraryFilterFacets.fileLocations,
        )
    }

    // The downloaded-books refresh runs on a background dispatcher, so one looper idle doesn't wait for it.
    private fun waitForUiState(
        condition: () -> Boolean,
    ) {
        repeat(50) {
            shadowOf(Looper.getMainLooper()).idle()
            Thread.sleep(10L)
            if (condition()) {
                return
            }
        }
        fail("Timed out waiting for AppViewModel state to settle.")
    }
}

private class CountingOnlineHealthCheck(
    override val sourceType: SourceType,
) : RemoteSourceHealthCheck {
    var callCount = 0
        private set

    override suspend fun check(): RemoteSourceHealthCheckResult {
        callCount += 1
        return RemoteSourceHealthCheckResult.Online
    }
}
