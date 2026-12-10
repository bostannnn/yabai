package com.example.unifiedreader.core.model

import com.example.unifiedreader.SourceCapability
import org.junit.Assert.assertEquals
import org.junit.Test

class SourceProfilesTest {
    @Test
    fun `kavita profile preserves every adapter fact`() {
        assertEquals(
            SourceProfile(
                displayName = "Kavita",
                startChoiceLine = "Manga, comics and books from a Kavita server",
                defaultServerUrl = "http://192.168.50.60:5000/",
                defaultBackupServerUrl = "http://100.84.32.88:5000/",
                capabilities = setOf(
                    SourceCapability.LIBRARY_LIST,
                    SourceCapability.FAST_SYNC,
                    SourceCapability.COMIC_PAGE_STREAMING,
                    SourceCapability.SERVER_COLLECTIONS,
                    SourceCapability.READING_LISTS,
                    SourceCapability.WANT_TO_READ,
                    SourceCapability.JOURNAL_SESSION_PUSH,
                    SourceCapability.BOOK_DESCRIPTIONS,
                    SourceCapability.PROGRESS_SYNC,
                ),
                remoteStreamFormats = setOf(FormatType.CBZ, FormatType.CBR),
                downloadFormats = setOf(FormatType.EPUB, FormatType.PDF, FormatType.CBZ, FormatType.CBR),
                supportsManualReadStatus = true,
                epubHasPrintedPageCount = false,
                filterPanels = comicPanels,
                localJournalWriteSyncState = SyncState.DIRTY,
                remoteReadingSessionSyncState = SyncState.CLEAN,
                libraryGridPagesFromDatabase = true,
                libraryRecomputeOffMain = true,
                libraryShelvesFromDatabase = true,
                newListKind = SourceListKind.ReadingList,
                sharedListsTitle = "Lists other people share",
                sharedListsUsePromotedCount = true,
                emptyListsTitle = "Empty lists",
                seriesGrouping = KavitaSeriesGrouping,
                showsSettingsFastSyncAction = true,
                serverAssetPathFragments = listOf("/api/Image/series-cover", "/api/Image/chapter-cover"),
                serverAssetPathPattern = null,
            ),
            SourceType.KAVITA.profile,
        )
    }

    @Test
    fun `stump profile preserves every adapter fact`() {
        assertEquals(
            SourceProfile(
                displayName = "Stump",
                startChoiceLine = "Comics, manga and books from a Stump server",
                defaultServerUrl = "http://192.168.50.60:10801/",
                defaultBackupServerUrl = "http://100.84.32.88:10801/",
                capabilities = setOf(
                    SourceCapability.LIBRARY_LIST,
                    SourceCapability.COMIC_PAGE_STREAMING,
                    SourceCapability.BOOK_DESCRIPTIONS,
                    SourceCapability.PROGRESS_SYNC,
                ),
                remoteStreamFormats = setOf(FormatType.CBZ, FormatType.CBR),
                downloadFormats = setOf(FormatType.CBZ, FormatType.CBR),
                supportsManualReadStatus = false,
                epubHasPrintedPageCount = false,
                filterPanels = comicPanels,
                localJournalWriteSyncState = SyncState.CLEAN,
                remoteReadingSessionSyncState = SyncState.CLEAN,
                libraryGridPagesFromDatabase = false,
                libraryRecomputeOffMain = false,
                libraryShelvesFromDatabase = false,
                newListKind = null,
                sharedListsTitle = "Public shelves of other people",
                sharedListsUsePromotedCount = false,
                emptyListsTitle = "Empty lists",
                seriesGrouping = StumpSeriesGrouping,
                showsSettingsFastSyncAction = false,
                serverAssetPathFragments = emptyList(),
                serverAssetPathPattern = """.*/(media|series)/[^/]+/thumbnail$""",
            ),
            SourceType.STUMP.profile,
        )
    }

    @Test
    fun `grimmory profile preserves every adapter fact`() {
        assertEquals(
            SourceProfile(
                displayName = "Grimmory",
                startChoiceLine = "Books from a Grimmory server",
                defaultServerUrl = "http://192.168.50.60:6060/",
                defaultBackupServerUrl = "http://100.84.32.88:6060/",
                capabilities = setOf(
                    SourceCapability.FAST_SYNC,
                    SourceCapability.SERVER_SHELVES,
                    SourceCapability.SMART_SHELVES,
                    SourceCapability.JOURNAL_SESSION_PUSH,
                    SourceCapability.BOOK_DESCRIPTIONS,
                    SourceCapability.PROGRESS_SYNC,
                ),
                remoteStreamFormats = setOf(FormatType.EPUB, FormatType.PDF),
                downloadFormats = setOf(FormatType.EPUB, FormatType.PDF, FormatType.CBZ, FormatType.CBR),
                supportsManualReadStatus = true,
                epubHasPrintedPageCount = true,
                filterPanels = allPanels,
                localJournalWriteSyncState = SyncState.DIRTY,
                remoteReadingSessionSyncState = SyncState.DIRTY,
                libraryGridPagesFromDatabase = false,
                libraryRecomputeOffMain = false,
                libraryShelvesFromDatabase = false,
                newListKind = SourceListKind.Shelf,
                sharedListsTitle = "Public shelves of other people",
                sharedListsUsePromotedCount = false,
                emptyListsTitle = "Empty shelves",
                seriesGrouping = null,
                showsSettingsFastSyncAction = false,
                serverAssetPathFragments = emptyList(),
                serverAssetPathPattern = """.*/api/v1/media/book/[^/]+/thumbnail$""",
            ),
            SourceType.GRIMMORY.profile,
        )
    }

    @Test
    fun `local profile preserves every device fact`() {
        assertEquals(
            SourceProfile(
                displayName = "Local",
                startChoiceLine = "Import EPUB, PDF, CBZ or CBR files",
                defaultServerUrl = "",
                defaultBackupServerUrl = "",
                capabilities = emptySet(),
                remoteStreamFormats = setOf(FormatType.CBZ, FormatType.CBR, FormatType.PDF, FormatType.EPUB),
                downloadFormats = emptySet(),
                supportsManualReadStatus = true,
                epubHasPrintedPageCount = false,
                filterPanels = listOf(
                    LibraryFilterPanel.Library,
                    LibraryFilterPanel.ReadingStatus,
                    LibraryFilterPanel.Format,
                    LibraryFilterPanel.Location,
                    LibraryFilterPanel.Author,
                    LibraryFilterPanel.Series,
                    LibraryFilterPanel.Pages,
                ),
                localJournalWriteSyncState = SyncState.CLEAN,
                remoteReadingSessionSyncState = SyncState.CLEAN,
                libraryGridPagesFromDatabase = false,
                libraryRecomputeOffMain = false,
                libraryShelvesFromDatabase = false,
                newListKind = null,
                sharedListsTitle = "Public shelves of other people",
                sharedListsUsePromotedCount = false,
                emptyListsTitle = "Empty lists",
                seriesGrouping = null,
                showsSettingsFastSyncAction = false,
                serverAssetPathFragments = emptyList(),
                serverAssetPathPattern = null,
            ),
            SourceType.LOCAL.profile,
        )
    }

    @Test
    fun `cross source list panels retain the full grimmory panel order`() {
        assertEquals(allPanels, AllLibraryFilterPanels)
        assertEquals(AllLibraryFilterPanels, availableLibraryFilterPanels(SourceType.GRIMMORY))
    }

    private val comicPanels = listOf(
        LibraryFilterPanel.Library,
        LibraryFilterPanel.ReadingStatus,
        LibraryFilterPanel.Language,
        LibraryFilterPanel.Format,
        LibraryFilterPanel.Location,
        LibraryFilterPanel.Genre,
        LibraryFilterPanel.Tag,
        LibraryFilterPanel.Series,
        LibraryFilterPanel.SetIn,
        LibraryFilterPanel.When,
        LibraryFilterPanel.Publisher,
        LibraryFilterPanel.Pages,
    )

    private val allPanels = listOf(
        LibraryFilterPanel.Library,
        LibraryFilterPanel.ReadingStatus,
        LibraryFilterPanel.Language,
        LibraryFilterPanel.Format,
        LibraryFilterPanel.Location,
        LibraryFilterPanel.Genre,
        LibraryFilterPanel.Tag,
        LibraryFilterPanel.Mood,
        LibraryFilterPanel.Author,
        LibraryFilterPanel.Series,
        LibraryFilterPanel.SetIn,
        LibraryFilterPanel.When,
        LibraryFilterPanel.Publisher,
        LibraryFilterPanel.Pages,
    )
}
