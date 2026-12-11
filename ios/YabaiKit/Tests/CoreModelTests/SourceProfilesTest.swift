import Testing
@testable import CoreModel

struct SourceProfilesTest {
  @Test("kavita profile preserves every adapter fact")
  func case1() {
    let expected = SourceProfile(
                displayName: "Kavita",
                startChoiceLine: "Manga, comics and books from a Kavita server",
                defaultServerUrl: "http://192.168.50.60:5000/",
                defaultBackupServerUrl: "http://100.84.32.88:5000/",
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
                remoteStreamFormats: [.CBZ, .CBR],
                downloadFormats: [.EPUB, .PDF, .CBZ, .CBR],
                supportsManualReadStatus: true,
                epubHasPrintedPageCount: false,
                filterPanels: comicPanels,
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
    #expect(expected == SourceType.KAVITA.profile)
  }
  @Test("stump profile preserves every adapter fact")
  func case2() {
    let expected = SourceProfile(
                displayName: "Stump",
                startChoiceLine: "Comics, manga and books from a Stump server",
                defaultServerUrl: "http://192.168.50.60:10801/",
                defaultBackupServerUrl: "http://100.84.32.88:10801/",
                capabilities: [
                    .LIBRARY_LIST,
                    .COMIC_PAGE_STREAMING,
                    .BOOK_DESCRIPTIONS,
                    .PROGRESS_SYNC,
                ],
                remoteStreamFormats: [.CBZ, .CBR],
                downloadFormats: [.CBZ, .CBR],
                supportsManualReadStatus: false,
                epubHasPrintedPageCount: false,
                filterPanels: comicPanels,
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
    #expect(expected == SourceType.STUMP.profile)
  }
  @Test("grimmory profile preserves every adapter fact")
  func case3() {
    let expected = SourceProfile(
                displayName: "Grimmory",
                startChoiceLine: "Books from a Grimmory server",
                defaultServerUrl: "http://192.168.50.60:6060/",
                defaultBackupServerUrl: "http://100.84.32.88:6060/",
                capabilities: [
                    .FAST_SYNC,
                    .SERVER_SHELVES,
                    .SMART_SHELVES,
                    .JOURNAL_SESSION_PUSH,
                    .BOOK_DESCRIPTIONS,
                    .PROGRESS_SYNC,
                ],
                remoteStreamFormats: [.EPUB, .PDF],
                downloadFormats: [.EPUB, .PDF, .CBZ, .CBR],
                supportsManualReadStatus: true,
                epubHasPrintedPageCount: true,
                filterPanels: allPanels,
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
    #expect(expected == SourceType.GRIMMORY.profile)
  }
  @Test("local profile preserves every device fact")
  func case4() {
    let expected = SourceProfile(
                displayName: "Local",
                startChoiceLine: "Import EPUB, PDF, CBZ or CBR files",
                defaultServerUrl: "",
                defaultBackupServerUrl: "",
                capabilities: [],
                remoteStreamFormats: [.CBZ, .CBR, .PDF, .EPUB],
                downloadFormats: [],
                supportsManualReadStatus: true,
                epubHasPrintedPageCount: false,
                filterPanels: [
                    .Library,
                    .ReadingStatus,
                    .Format,
                    .Location,
                    .Author,
                    .Series,
                    .Pages,
                ],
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
    #expect(expected == SourceType.LOCAL.profile)
  }
  @Test("cross source list panels retain the full grimmory panel order")
  func crossSourcePanels() {
    #expect(allPanels == AllLibraryFilterPanels)
    #expect(AllLibraryFilterPanels == availableLibraryFilterPanels(.GRIMMORY))
  }
  private let comicPanels: [LibraryFilterPanel] = [

        .Library,
        .ReadingStatus,
        .Language,
        .Format,
        .Location,
        .Genre,
        .Tag,
        .Series,
        .SetIn,
        .When,
        .Publisher,
        .Pages,
  ]
  private let allPanels: [LibraryFilterPanel] = [

        .Library,
        .ReadingStatus,
        .Language,
        .Format,
        .Location,
        .Genre,
        .Tag,
        .Mood,
        .Author,
        .Series,
        .SetIn,
        .When,
        .Publisher,
        .Pages,
  ]
}
