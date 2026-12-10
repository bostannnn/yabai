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
)

val SourceType.profile: SourceProfile
    get() = when (this) {
        SourceType.KAVITA -> KavitaProfile
        SourceType.STUMP -> StumpProfile
        SourceType.GRIMMORY -> GrimmoryProfile
        SourceType.LOCAL -> LocalProfile
    }

internal const val DefaultKavitaServerUrl = "http://192.168.50.60:5000/"
internal const val DefaultKavitaBackupServerUrl = "http://100.84.32.88:5000/"
internal const val DefaultGrimmoryServerUrl = "http://192.168.50.60:6060/"
internal const val DefaultGrimmoryBackupServerUrl = "http://100.84.32.88:6060/"
internal const val DefaultStumpServerUrl = "http://192.168.50.60:10801/"
internal const val DefaultStumpBackupServerUrl = "http://100.84.32.88:10801/"

private val KavitaProfile = SourceProfile(
    displayName = "Kavita",
    startChoiceLine = "Manga, comics and books from a Kavita server",
    defaultServerUrl = DefaultKavitaServerUrl,
    defaultBackupServerUrl = DefaultKavitaBackupServerUrl,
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

private val StumpProfile = SourceProfile(
    displayName = "Stump",
    startChoiceLine = "Comics, manga and books from a Stump server",
    defaultServerUrl = DefaultStumpServerUrl,
    defaultBackupServerUrl = DefaultStumpBackupServerUrl,
    capabilities = setOf(
        SourceCapability.LIBRARY_LIST,
        SourceCapability.COMIC_PAGE_STREAMING,
        SourceCapability.BOOK_DESCRIPTIONS,
        SourceCapability.PROGRESS_SYNC,
    ),
    remoteStreamFormats = ComicReaderFormats,
    downloadFormats = ComicReaderFormats,
    // Stump completion/unread mutations are unreliable for direct actions. Keep this
    // source-scoped workaround until that mutation path matures.
    supportsManualReadStatus = false,
    epubHasPrintedPageCount = false,
    filterPanels = ComicLibraryFilterPanels,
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
)

private val GrimmoryProfile = SourceProfile(
    displayName = "Grimmory",
    startChoiceLine = "Books from a Grimmory server",
    defaultServerUrl = DefaultGrimmoryServerUrl,
    defaultBackupServerUrl = DefaultGrimmoryBackupServerUrl,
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

private val LocalProfile = SourceProfile(
    displayName = "Local",
    startChoiceLine = "Import EPUB, PDF, CBZ or CBR files",
    defaultServerUrl = "",
    defaultBackupServerUrl = "",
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
