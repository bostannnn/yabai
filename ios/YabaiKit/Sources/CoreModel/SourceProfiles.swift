// Port of SourceProfiles.kt. Every adapter states every fact explicitly.
public enum SourceListKind: String, CaseIterable, Hashable, Sendable {
  case ReadingList, Shelf
}

public struct SourceProfile: Hashable, Sendable, ModelCopying {
  public var displayName: String
  public var startChoiceLine: String
  public var defaultServerUrl: String
  public var defaultBackupServerUrl: String
  public var capabilities: ModelOrderedSet<SourceCapability>
  public var remoteStreamFormats: ModelOrderedSet<FormatType>
  public var downloadFormats: ModelOrderedSet<FormatType>
  public var supportsManualReadStatus: Bool
  public var epubHasPrintedPageCount: Bool
  public var filterPanels: [LibraryFilterPanel]
  public var localJournalWriteSyncState: SyncState
  public var remoteReadingSessionSyncState: SyncState
  public var libraryGridPagesFromDatabase: Bool
  public var libraryRecomputeOffMain: Bool
  public var libraryShelvesFromDatabase: Bool
  public var newListKind: SourceListKind?
  public var sharedListsTitle: String
  public var sharedListsUsePromotedCount: Bool
  public var emptyListsTitle: String
  public var seriesGrouping: SeriesGrouping?
  public var showsSettingsFastSyncAction: Bool
  public var serverAssetPathFragments: [String]
  public var serverAssetPathPattern: String?

  public init(
    displayName: String,
    startChoiceLine: String,
    defaultServerUrl: String,
    defaultBackupServerUrl: String,
    capabilities: ModelOrderedSet<SourceCapability>,
    remoteStreamFormats: ModelOrderedSet<FormatType>,
    downloadFormats: ModelOrderedSet<FormatType>,
    supportsManualReadStatus: Bool,
    epubHasPrintedPageCount: Bool,
    filterPanels: [LibraryFilterPanel],
    localJournalWriteSyncState: SyncState,
    remoteReadingSessionSyncState: SyncState,
    libraryGridPagesFromDatabase: Bool,
    libraryRecomputeOffMain: Bool,
    libraryShelvesFromDatabase: Bool,
    newListKind: SourceListKind?,
    sharedListsTitle: String,
    sharedListsUsePromotedCount: Bool,
    emptyListsTitle: String,
    seriesGrouping: SeriesGrouping?,
    showsSettingsFastSyncAction: Bool,
    serverAssetPathFragments: [String],
    serverAssetPathPattern: String?
  ) {
    self.displayName = displayName
    self.startChoiceLine = startChoiceLine
    self.defaultServerUrl = defaultServerUrl
    self.defaultBackupServerUrl = defaultBackupServerUrl
    self.capabilities = capabilities
    self.remoteStreamFormats = remoteStreamFormats
    self.downloadFormats = downloadFormats
    self.supportsManualReadStatus = supportsManualReadStatus
    self.epubHasPrintedPageCount = epubHasPrintedPageCount
    self.filterPanels = filterPanels
    self.localJournalWriteSyncState = localJournalWriteSyncState
    self.remoteReadingSessionSyncState = remoteReadingSessionSyncState
    self.libraryGridPagesFromDatabase = libraryGridPagesFromDatabase
    self.libraryRecomputeOffMain = libraryRecomputeOffMain
    self.libraryShelvesFromDatabase = libraryShelvesFromDatabase
    self.newListKind = newListKind
    self.sharedListsTitle = sharedListsTitle
    self.sharedListsUsePromotedCount = sharedListsUsePromotedCount
    self.emptyListsTitle = emptyListsTitle
    self.seriesGrouping = seriesGrouping
    self.showsSettingsFastSyncAction = showsSettingsFastSyncAction
    self.serverAssetPathFragments = serverAssetPathFragments
    self.serverAssetPathPattern = serverAssetPathPattern
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.displayName) == textKey(rhs.displayName)
      && textKey(lhs.startChoiceLine) == textKey(rhs.startChoiceLine)
      && textKey(lhs.defaultServerUrl) == textKey(rhs.defaultServerUrl)
      && textKey(lhs.defaultBackupServerUrl) == textKey(rhs.defaultBackupServerUrl)
      && lhs.capabilities == rhs.capabilities
      && lhs.remoteStreamFormats == rhs.remoteStreamFormats
      && lhs.downloadFormats == rhs.downloadFormats
      && lhs.supportsManualReadStatus == rhs.supportsManualReadStatus
      && lhs.epubHasPrintedPageCount == rhs.epubHasPrintedPageCount
      && lhs.filterPanels == rhs.filterPanels
      && lhs.localJournalWriteSyncState == rhs.localJournalWriteSyncState
      && lhs.remoteReadingSessionSyncState == rhs.remoteReadingSessionSyncState
      && lhs.libraryGridPagesFromDatabase == rhs.libraryGridPagesFromDatabase
      && lhs.libraryRecomputeOffMain == rhs.libraryRecomputeOffMain
      && lhs.libraryShelvesFromDatabase == rhs.libraryShelvesFromDatabase
      && lhs.newListKind == rhs.newListKind
      && textKey(lhs.sharedListsTitle) == textKey(rhs.sharedListsTitle)
      && lhs.sharedListsUsePromotedCount == rhs.sharedListsUsePromotedCount
      && textKey(lhs.emptyListsTitle) == textKey(rhs.emptyListsTitle)
      && lhs.seriesGrouping == rhs.seriesGrouping
      && lhs.showsSettingsFastSyncAction == rhs.showsSettingsFastSyncAction
      && lhs.serverAssetPathFragments.map(textKey) == rhs.serverAssetPathFragments.map(textKey)
      && lhs.serverAssetPathPattern.map(textKey) == rhs.serverAssetPathPattern.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.displayName))
    hasher.combine(textKey(self.startChoiceLine))
    hasher.combine(textKey(self.defaultServerUrl))
    hasher.combine(textKey(self.defaultBackupServerUrl))
    hasher.combine(self.capabilities)
    hasher.combine(self.remoteStreamFormats)
    hasher.combine(self.downloadFormats)
    hasher.combine(self.supportsManualReadStatus)
    hasher.combine(self.epubHasPrintedPageCount)
    hasher.combine(self.filterPanels)
    hasher.combine(self.localJournalWriteSyncState)
    hasher.combine(self.remoteReadingSessionSyncState)
    hasher.combine(self.libraryGridPagesFromDatabase)
    hasher.combine(self.libraryRecomputeOffMain)
    hasher.combine(self.libraryShelvesFromDatabase)
    hasher.combine(self.newListKind)
    hasher.combine(textKey(self.sharedListsTitle))
    hasher.combine(self.sharedListsUsePromotedCount)
    hasher.combine(textKey(self.emptyListsTitle))
    hasher.combine(self.seriesGrouping)
    hasher.combine(self.showsSettingsFastSyncAction)
    hasher.combine(self.serverAssetPathFragments.map(textKey))
    hasher.combine(self.serverAssetPathPattern.map(textKey))
  }
}

extension SourceType {
  public var profile: SourceProfile {
    switch self {
    case .KAVITA: KavitaProfile
    case .STUMP: StumpProfile
    case .GRIMMORY: GrimmoryProfile
    case .LOCAL: LocalProfile
    }
  }
}

let DefaultKavitaServerUrl = "http://192.168.50.60:5000/"
let DefaultKavitaBackupServerUrl = "http://100.84.32.88:5000/"
let DefaultGrimmoryServerUrl = "http://192.168.50.60:6060/"
let DefaultGrimmoryBackupServerUrl = "http://100.84.32.88:6060/"
let DefaultStumpServerUrl = "http://192.168.50.60:10801/"
let DefaultStumpBackupServerUrl = "http://100.84.32.88:10801/"

private let KavitaProfile = SourceProfile(
    displayName: "Kavita",
    startChoiceLine: "Manga, comics and books from a Kavita server",
    defaultServerUrl: DefaultKavitaServerUrl,
    defaultBackupServerUrl: DefaultKavitaBackupServerUrl,
    capabilities: [
        .LIBRARY_LIST,
        .FAST_SYNC,
        .COMIC_PAGE_STREAMING,
        .SERVER_COLLECTIONS,
        .READING_LISTS,
        .WANT_TO_READ,
        .JOURNAL_SESSION_PUSH,
        .BOOK_DESCRIPTIONS,
        .PROGRESS_SYNC,
    ],
    remoteStreamFormats: ComicReaderFormats,
    downloadFormats: AppReadableFormats,
    supportsManualReadStatus: true,
    epubHasPrintedPageCount: false,
    filterPanels: ComicLibraryFilterPanels,
    localJournalWriteSyncState: .DIRTY,
    remoteReadingSessionSyncState: .CLEAN,
    libraryGridPagesFromDatabase: true,
    libraryRecomputeOffMain: true,
    libraryShelvesFromDatabase: true,
    newListKind: .ReadingList,
    sharedListsTitle: "Lists other people share",
    sharedListsUsePromotedCount: true,
    emptyListsTitle: "Empty lists",
    seriesGrouping: KavitaSeriesGrouping,
    showsSettingsFastSyncAction: true,
    serverAssetPathFragments: ["/api/Image/series-cover", "/api/Image/chapter-cover"],
    serverAssetPathPattern: nil
)

private let StumpProfile = SourceProfile(
    displayName: "Stump",
    startChoiceLine: "Comics, manga and books from a Stump server",
    defaultServerUrl: DefaultStumpServerUrl,
    defaultBackupServerUrl: DefaultStumpBackupServerUrl,
    capabilities: [
        .LIBRARY_LIST,
        .COMIC_PAGE_STREAMING,
        .BOOK_DESCRIPTIONS,
        .PROGRESS_SYNC,
    ],
    remoteStreamFormats: ComicReaderFormats,
    downloadFormats: ComicReaderFormats,
    // Stump completion/unread mutations are unreliable for direct actions. Keep this
    // source-scoped workaround until that mutation path matures.
    supportsManualReadStatus: false,
    epubHasPrintedPageCount: false,
    filterPanels: ComicLibraryFilterPanels,
    localJournalWriteSyncState: .CLEAN,
    remoteReadingSessionSyncState: .CLEAN,
    libraryGridPagesFromDatabase: false,
    libraryRecomputeOffMain: false,
    libraryShelvesFromDatabase: false,
    newListKind: nil,
    sharedListsTitle: "Public shelves of other people",
    sharedListsUsePromotedCount: false,
    emptyListsTitle: "Empty lists",
    seriesGrouping: StumpSeriesGrouping,
    showsSettingsFastSyncAction: false,
    serverAssetPathFragments: [],
    serverAssetPathPattern: ".*/(media|series)/[^/]+/thumbnail$"
)

private let GrimmoryProfile = SourceProfile(
    displayName: "Grimmory",
    startChoiceLine: "Books from a Grimmory server",
    defaultServerUrl: DefaultGrimmoryServerUrl,
    defaultBackupServerUrl: DefaultGrimmoryBackupServerUrl,
    capabilities: [
        .FAST_SYNC,
        .SERVER_SHELVES,
        .SMART_SHELVES,
        .JOURNAL_SESSION_PUSH,
        .BOOK_DESCRIPTIONS,
        .PROGRESS_SYNC,
    ],
    remoteStreamFormats: BookReaderFormats,
    downloadFormats: AppReadableFormats,
    supportsManualReadStatus: true,
    epubHasPrintedPageCount: true,
    filterPanels: AllLibraryFilterPanels,
    localJournalWriteSyncState: .DIRTY,
    remoteReadingSessionSyncState: .DIRTY,
    libraryGridPagesFromDatabase: false,
    libraryRecomputeOffMain: false,
    libraryShelvesFromDatabase: false,
    newListKind: .Shelf,
    sharedListsTitle: "Public shelves of other people",
    sharedListsUsePromotedCount: false,
    emptyListsTitle: "Empty shelves",
    seriesGrouping: nil,
    showsSettingsFastSyncAction: false,
    serverAssetPathFragments: [],
    serverAssetPathPattern: ".*/api/v1/media/book/[^/]+/thumbnail$"
)

private let LocalProfile = SourceProfile(
    displayName: "Local",
    startChoiceLine: "Import EPUB, PDF, CBZ or CBR files",
    defaultServerUrl: "",
    defaultBackupServerUrl: "",
    capabilities: [],
    remoteStreamFormats: ModelOrderedSet(FormatType.allCases),
    downloadFormats: [],
    supportsManualReadStatus: true,
    epubHasPrintedPageCount: false,
    filterPanels: LocalLibraryFilterPanels,
    localJournalWriteSyncState: .CLEAN,
    remoteReadingSessionSyncState: .CLEAN,
    libraryGridPagesFromDatabase: false,
    libraryRecomputeOffMain: false,
    libraryShelvesFromDatabase: false,
    newListKind: nil,
    sharedListsTitle: "Public shelves of other people",
    sharedListsUsePromotedCount: false,
    emptyListsTitle: "Empty lists",
    seriesGrouping: nil,
    showsSettingsFastSyncAction: false,
    serverAssetPathFragments: [],
    serverAssetPathPattern: nil
)
