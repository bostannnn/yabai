@testable import AppCore
import CoreModel
import Testing

struct RemoteItemScopeIdsTest {
  private func sampleItem(id: String, format: FormatType, isLocalImport: Bool = false) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: isLocalImport ? .LOCAL : .KAVITA,
      libraryId: isLocalImport ? "local-imports" : SourceType.KAVITA.remoteLibraryId("k-comics"),
      remoteId: isLocalImport ? nil : id, isLocalImport: isLocalImport,
      title: "Sample Item", format: format)
  }

  private var remote: ReadableItem { sampleItem(id: "book-1", format: .EPUB) }
  private var imported: ReadableItem { sampleItem(id: "local-1", format: .EPUB, isLocalImport: true) }

  @Test func theSameCatalogListsScopeSetsAreWorkedOutOnce() {
    RemoteItemScopeIds.$cache.withValue(.init()) {
      let catalog = [remote, imported]
      let itemIds = catalog.remoteItemLocalStateScopeItemIds()
      let entry = RemoteItemScopeIds.of(catalog)
      #expect(itemIds == [remote.id])
      #expect(catalog.remoteItemLocalStateScopeItemIds() == itemIds)
      #expect(entry.computationCount == 1)
      #expect(catalog.remoteItemLocalAvailabilityScopeIds() == catalog.remoteItemLocalAvailabilityScopeIds())
      #expect(entry.computationCount == 2)
      #expect(catalog.remoteItemLocalStateSourceLibraryScopeIds() == catalog.remoteItemLocalStateSourceLibraryScopeIds())
      #expect(entry.computationCount == 3)
      #expect(RemoteItemScopeIds.of(catalog) === entry)
    }
  }

  @Test func addedConcurrentReadersBuildEachLazySetOnce() async {
    // AppUiState.kt RemoteItemScopeIds uses synchronized lazy sets. Availability also needs item IDs.
    let catalog = [sampleItem(id: "shared", format: .PDF)]
    let entry = RemoteItemScopeIds.of(catalog)
    #expect(entry.computationCount == 0)
    // Read the entry itself: other suites run in parallel and can replace the one process-wide entry.
    await withTaskGroup(of: ModelStringSet.self) { group in
      for _ in 0..<32 {
        group.addTask { entry.availabilityScopeIds }
      }
      for await ids in group { #expect(ids == ["shared"]) }
    }
    #expect(entry.computationCount == 2)
    #expect(entry.itemIds == ["shared"])
    #expect(entry.sourceLibraryScopeIds == ["KAVITA:kavita:library:k-comics"])
    #expect(entry.computationCount == 3)
  }

  @Test func aNewCatalogListGetsItsOwnScopeSetsEvenWithTheSameBooks() {
    RemoteItemScopeIds.$cache.withValue(.init()) {
      let catalog = [remote, imported]
      let itemIds = catalog.remoteItemLocalStateScopeItemIds()
      let entry = RemoteItemScopeIds.of(catalog)
      let refreshed = [remote, imported, sampleItem(id: "book-2", format: .PDF)]
      #expect(refreshed.remoteItemLocalStateScopeItemIds() == [remote.id, "book-2"])
      #expect([remote, imported].remoteItemLocalStateScopeItemIds() == itemIds)
      #expect(RemoteItemScopeIds.of([remote, imported]) !== entry)
    }
  }

  @Test func addedEqualRebuildHitsAndPartialComputationsLeaveTheCatalogCached() {
    RemoteItemScopeIds.$cache.withValue(.init()) {
      // AppUiState.kt RemoteItemScopeIds retains only the last catalog. Swift uses content equality.
      let entry = RemoteItemScopeIds.of([remote, imported])
      #expect([remote].computeRemoteItemLocalStateScopeItemIds() == [remote.id])
      #expect([remote].computeRemoteItemLocalAvailabilityScopeIds(itemIds: ["custom"]) == ["custom"])
      #expect(RemoteItemScopeIds.of([remote, imported]) === entry)
      #expect(RemoteItemScopeIds.of([remote.copy { $0.title = "Renamed" }, imported]) !== entry)
    }
  }

  @Test func addedLinkedScopesAndSeriesAvailability() {
    // AppUiState.kt adds remote IDs first, then the series containers, and links libraries in encounter order.
    let comic = ReadableItem(
      id: "c", sourceType: .KAVITA, libraryId: "z", remoteFileType: "42", title: "Issue", format: .CBZ)
    let other = ReadableItem(id: "a", sourceType: .GRIMMORY, libraryId: "z", title: "Book", format: .EPUB)
    let catalog = [imported, comic, other, comic.copy { $0.id = "b" }, other]
    #expect(Array(catalog.remoteItemLocalStateScopeItemIds()) == ["c", "a", "b"])
    #expect(Array(catalog.remoteItemLocalStateSourceLibraryScopeIds()) == ["KAVITA:z", "GRIMMORY:z"])
    #expect(Array(catalog.remoteItemLocalAvailabilityScopeIds()) == ["c", "a", "b", "kavita:series:z::42"])
    #expect(Array(catalog.computeRemoteItemLocalAvailabilityScopeIds(itemIds: ["x"])) == ["x", "kavita:series:z::42"])
  }

  @Test func addedKnownScopeKeptAndEmptyKnownSetFilled() {
    // AppUiState.kt withRemoteItemLocalState defaults to the full catalog. Refresh fills an empty
    // known set only when both scope sets still match and the previous state was known.
    let state = AppUiState(items: [remote, imported]).withRemoteItemLocalState(
      downloadedRemoteItemIds: ["book-1"], locallyAvailableRemoteItemIds: ["available"])
    #expect(state.remoteItemLocalStateItemIds == ["book-1"])
    #expect(state.remoteItemLocalAvailabilityScopeIds == ["book-1"])
    #expect(state.remoteItemLocalStateKnownSourceLibraryScopeIds == ["KAVITA:kavita:library:k-comics"])
    #expect(state.isRemoteItemLocalStateKnown)
    #expect(!state.isRemoteItemLocalStateRefreshing)
    var expected = state
    expected.isRemoteItemLocalStateRefreshing = true
    #expect(state.withRemoteItemLocalStateRefreshPending() == expected)
    var legacy = state
    legacy.remoteItemLocalStateKnownSourceLibraryScopeIds = []
    #expect(legacy.withRemoteItemLocalStateRefreshPending() == expected)
    legacy.isRemoteItemLocalStateKnown = false
    #expect(legacy.withRemoteItemLocalStateRefreshPending().remoteItemLocalStateKnownSourceLibraryScopeIds.isEmpty)
  }

  @Test func addedChangingEitherScopeInvalidatesKnowledgeButKeepsLocalResults() {
    // AppUiState.kt withRemoteItemLocalStateRefreshPending compares both sets independently.
    let state = AppUiState(items: [remote]).withRemoteItemLocalState(
      downloadedRemoteItemIds: ["d"], locallyAvailableRemoteItemIds: ["a"])
    let changedIDs = state.withRemoteItemLocalStateRefreshPending(itemIds: [])
    let changedAvailability = state.withRemoteItemLocalStateRefreshPending(availabilityScopeIds: ["series"])
    #expect(changedIDs.remoteItemLocalStateItemIds.isEmpty)
    #expect(changedAvailability.remoteItemLocalAvailabilityScopeIds == ["series"])
    for changed in [changedIDs, changedAvailability] {
      #expect(!changed.isRemoteItemLocalStateKnown)
      #expect(changed.remoteItemLocalStateKnownSourceLibraryScopeIds.isEmpty)
      #expect(changed.isRemoteItemLocalStateRefreshing)
      #expect(changed.downloadedRemoteItemIds == ["d"])
      #expect(changed.locallyAvailableRemoteItemIds == ["a"])
    }
  }

  @Test func addedPartialKnowledgeSurvivesOnlyWithinScopeAndCannotPromoteItself() {
    // AppUiState.kt requires isKnown AND coverage. A pending refresh preserves partial knowledge.
    let state = AppUiState(items: [remote, remote.copy { $0.id = "book-2"; $0.libraryId = "second" }])
    let partial = state.withRemoteItemLocalState(
      downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [], knownSourceLibraryScopeIds: ["KAVITA:second"])
    #expect(!partial.isRemoteItemLocalStateKnown)
    let refresh = partial.withRemoteItemLocalStateRefreshPending()
    #expect(!refresh.isRemoteItemLocalStateKnown)
    #expect(refresh.remoteItemLocalStateKnownSourceLibraryScopeIds == ["KAVITA:second"])
    #expect(refresh.withRemoteItemLocalStateRefreshPending(itemIds: []).remoteItemLocalStateKnownSourceLibraryScopeIds.isEmpty)
    let unknown = state.withRemoteItemLocalState(
      downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [], isKnown: false, isRefreshing: true)
    #expect(unknown.remoteItemLocalStateKnownSourceLibraryScopeIds.isEmpty)
    #expect(unknown.isRemoteItemLocalStateRefreshing)
    let covered = state.withRemoteItemLocalState(
      downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [], isKnown: false,
      knownSourceLibraryScopeIds: state.items.remoteItemLocalStateSourceLibraryScopeIds())
    #expect(!covered.isRemoteItemLocalStateKnown)
    #expect(!covered.withRemoteItemLocalStateRefreshPending().isRemoteItemLocalStateKnown)
  }

  @Test func addedSameItemMovedToAnotherLibraryNeedsCoverageAgain() {
    // AppUiState.kt rechecks containsAll even when both ID sets are unchanged.
    var state = AppUiState(items: [remote]).withRemoteItemLocalState(
      downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [])
    state.items = [remote.copy { $0.libraryId = "elsewhere" }]
    let pending = state.withRemoteItemLocalStateRefreshPending()
    #expect(!pending.isRemoteItemLocalStateKnown)
    #expect(pending.remoteItemLocalStateKnownSourceLibraryScopeIds == state.remoteItemLocalStateKnownSourceLibraryScopeIds)
    let local = AppUiState(items: [imported]).withRemoteItemLocalState(
      downloadedRemoteItemIds: [], locallyAvailableRemoteItemIds: [])
    #expect(local.isRemoteItemLocalStateKnown)
    #expect(local.remoteItemLocalStateKnownSourceLibraryScopeIds.isEmpty)
  }
}
