package com.example.unifiedreader.core.model

import com.example.unifiedreader.SourceCapability

/** The manually created list a server keeps. */
enum class SourceListKind {
    ReadingList,
    Shelf,
}

/**
 * Facts about the adapters shipped by this app. Every source states every fact explicitly.
 * Reader streaming and downloads differ; journal writes and recorded sessions also retain
 * separate policies because Kavita journal writes are dirty but its recorded sessions are clean.
 */
data class SourceProfile(
    val displayName: String,
    val startChoiceLine: String,
    val defaultServerUrl: String,
    val defaultBackupServerUrl: String,
    /** What an address looks like, in the empty field: this server's usual port. */
    val serverUrlExample: String,
    val capabilities: Set<SourceCapability>,
    val remoteStreamFormats: Set<FormatType>,
    val downloadFormats: Set<FormatType>,
    val supportsManualReadStatus: Boolean,
    val epubHasPrintedPageCount: Boolean,
    val filterPanels: List<LibraryFilterPanel>,
    val localJournalWriteSyncState: SyncState,
    val remoteReadingSessionSyncState: SyncState,
    val libraryGridPagesFromDatabase: Boolean,
    val libraryRecomputeOffMain: Boolean,
    val libraryShelvesFromDatabase: Boolean,
    val newListKind: SourceListKind?,
    val sharedListsTitle: String,
    val sharedListsUsePromotedCount: Boolean,
    val emptyListsTitle: String,
    val seriesGrouping: SeriesGrouping?,
    // The Settings action differs from FAST_SYNC: Grimmory only uses its selective refresh internally.
    val showsSettingsFastSyncAction: Boolean,
    val serverAssetPathFragments: List<String>,
    val serverAssetPathPattern: String?,
    val comicPageCountOnOpen: Boolean = false,
    val comicDefaultsRequireComics: Boolean = false,
    val streamOnlyFileTypes: Set<String> = emptySet(),
    val uploadsHiddenItems: Boolean = false,
    val syncReadingAttempts: Boolean = false,
    val independentJournalFields: Boolean = false,
    val shelvesInAdditionOrder: Boolean = false,
    val canDeleteShelves: Boolean = true,
    val canRenameShelves: Boolean = true,
    val refreshListsOnBook: Boolean = true,
    val shelfDescription: String? = null,
    val syncExplanation: String? = null,
    val firstSyncLead: String = "Books appear as they arrive, so you can start reading now.",
)

val SourceType.profile: SourceProfile
    get() = when (this) {
        SourceType.KAVITA -> KavitaProfile
        SourceType.GRIMMORY -> GrimmoryProfile
        SourceType.BOOKORBIT -> BookOrbitProfile
        SourceType.LOCAL -> LocalProfile
    }

private val KavitaProfile = SourceProfile(
    displayName = "Kavita",
    startChoiceLine = "Manga, comics and books from a Kavita server",
    defaultServerUrl = "",
    defaultBackupServerUrl = "",
    serverUrlExample = "http://192.168.1.10:5000",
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
    remoteStreamFormats = ComicReaderFormats,
    downloadFormats = AppReadableFormats,
    supportsManualReadStatus = true,
    epubHasPrintedPageCount = false,
    filterPanels = ComicLibraryFilterPanels,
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
)

private val GrimmoryProfile = SourceProfile(
    displayName = "Grimmory",
    startChoiceLine = "Books from a Grimmory server",
    defaultServerUrl = "",
    defaultBackupServerUrl = "",
    serverUrlExample = "http://192.168.1.10:6060",
    capabilities = setOf(
        SourceCapability.FAST_SYNC,
        SourceCapability.SERVER_SHELVES,
        SourceCapability.SMART_SHELVES,
        SourceCapability.JOURNAL_SESSION_PUSH,
        SourceCapability.BOOK_DESCRIPTIONS,
        SourceCapability.PROGRESS_SYNC,
    ),
    remoteStreamFormats = BookReaderFormats,
    downloadFormats = AppReadableFormats,
    supportsManualReadStatus = true,
    epubHasPrintedPageCount = true,
    filterPanels = AllLibraryFilterPanels,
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
)

private val BookOrbitProfile = SourceProfile(
    displayName = "BookOrbit",
    firstSyncLead = "Getting your books from BookOrbit.",
    startChoiceLine = "Books and comics from a BookOrbit server",
    defaultServerUrl = "",
    defaultBackupServerUrl = "",
    serverUrlExample = "http://192.168.1.10:3000",
    capabilities = setOf(
        SourceCapability.FAST_SYNC,
        SourceCapability.LIBRARY_LIST, SourceCapability.BOOK_DESCRIPTIONS, SourceCapability.COMIC_PAGE_STREAMING,
        SourceCapability.PROGRESS_SYNC, SourceCapability.JOURNAL_SESSION_PUSH,
        SourceCapability.SERVER_SHELVES, SourceCapability.WANT_TO_READ,
    ),
    comicPageCountOnOpen = true,
    comicDefaultsRequireComics = true,
    streamOnlyFileTypes = setOf("CB7"),
    uploadsHiddenItems = true,
    syncReadingAttempts = true,
    independentJournalFields = true,
    remoteStreamFormats = AppReadableFormats,
    downloadFormats = AppReadableFormats,
    supportsManualReadStatus = true,
    epubHasPrintedPageCount = true,
    filterPanels = AllLibraryFilterPanels,
    localJournalWriteSyncState = SyncState.DIRTY,
    remoteReadingSessionSyncState = SyncState.DIRTY,
    libraryGridPagesFromDatabase = true,
    libraryRecomputeOffMain = true,
    libraryShelvesFromDatabase = true,
    newListKind = SourceListKind.Shelf,
    shelvesInAdditionOrder = true,
    canRenameShelves = false,
    canDeleteShelves = false,
    refreshListsOnBook = false,
    shelfDescription = "Books and comics stay in the order you add them.",
    sharedListsTitle = "Public shelves of other people",
    sharedListsUsePromotedCount = false,
    emptyListsTitle = "Empty shelves",
    seriesGrouping = BookOrbitSeriesGrouping,
    syncExplanation = "The library refreshes by itself with new books and reading from other devices. " +
        "Sync also brings ratings, notes and statuses set elsewhere, old reads added by hand, " +
        "removed books and highlights of books you have not opened.",
    showsSettingsFastSyncAction = false,
    serverAssetPathFragments = emptyList(),
    serverAssetPathPattern = """.*/api/v1/books/[0-9]+/(thumbnail|cover)$""",
)

val SourceType.requiresUsername: Boolean get() = this != SourceType.BOOKORBIT

private val LocalProfile = SourceProfile(
    displayName = "Local",
    startChoiceLine = "Import EPUB, PDF, CBZ or CBR files",
    defaultServerUrl = "",
    defaultBackupServerUrl = "",
    serverUrlExample = "",
    capabilities = emptySet(),
    remoteStreamFormats = FormatType.entries.toSet(),
    downloadFormats = emptySet(),
    supportsManualReadStatus = true,
    epubHasPrintedPageCount = false,
    filterPanels = LocalLibraryFilterPanels,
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
)
