import CoreCommon
import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureLibrary

struct LibraryBrowsePreferencesStoreTest {
  @Test func unreadFirstIsDefaultAndChangingItLeavesOtherSettingsAlone() {
    var values = MutablePreferences()
    values.writeFadeReadItems(fadeReadItems: true)
    #expect(values.snapshot.toLibraryBrowsePreferences().seriesUnreadFirst)
    values.writeSeriesUnreadFirst(false)
    #expect(!values.snapshot.toLibraryBrowsePreferences().seriesUnreadFirst)
    #expect(values.snapshot.toLibraryBrowsePreferences().fadeReadItems)
    values.writeSeriesUnreadFirst(true)
    #expect(values.snapshot.toLibraryBrowsePreferences().seriesUnreadFirst)
    #expect(values.snapshot.toLibraryBrowsePreferences().fadeReadItems)
    #expect(values["library_series_unread_first"] == nil)
  }

  @Test func seriesOrderIsSharedByAllSourcesAndRestoredOnStartup() async throws {
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      let coordinator = LibraryBrowseStateCoordinator(preferencesStore: store)
      try await coordinator.persistSeriesUnreadFirst(false)
      _ = try await libraryFirst(store.preferencesFlow) { !$0.seriesUnreadFirst }
      #expect(!coordinator.restoreState().seriesUnreadFirst)
      #expect(!loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup).seriesUnreadFirst)
      try await coordinator.persistSeriesUnreadFirst(true)
      _ = try await libraryFirst(store.preferencesFlow) { $0.seriesUnreadFirst }
      #expect(loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup) == LibraryBrowsePreferences())
      #expect(fixture.startup.getBoolean("library_series_unread_first") == nil)
    }
  }

  @Test("persists per-source filters and sort modes") func persistence() async throws {
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      let filters = LibraryFilterState(
        formats: [.EPUB], libraries: ["kavita:library:books"], fileLocations: [.LOCAL],
        pages: LibraryPageRange(min: 150, max: 300, includeUnknown: true),
        authors: ["Ursula K. Le Guin"], series: ["Earthsea"], publishers: ["Parnassus"],
        genres: ["Fantasy"], tags: ["Wizard"], languages: ["English"])
      try await store.setFilters(sourceType: .KAVITA, filters: filters)
      try await store.setSortMode(sourceType: .KAVITA, sortMode: .TITLE)
      try await store.setGridCellSizeDp(gridCellSizeDp: 140)
      let value = try await libraryFirst(store.preferencesFlow) {
        $0.filtersBySource[.KAVITA] == filters && $0.sortsBySource[.KAVITA] == .TITLE
          && $0.gridCellSizeDp == 140
      }
      #expect(value.filtersBySource[.KAVITA] == filters)
      #expect(value.sortsBySource[.KAVITA] == .TITLE)
      #expect(value.gridCellSizeDp == 140)
    }
  }
  @Test("default sort mode is last read and is not stored explicitly") func defaultSort()
    async throws
  {
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      try await store.setSortMode(sourceType: .LOCAL, sortMode: .TITLE)
      _ = try await libraryFirst(store.preferencesFlow) { $0.sortsBySource[.LOCAL] == .TITLE }
      try await store.setSortMode(sourceType: .LOCAL, sortMode: defaultLibrarySortMode)
      let value = try await libraryFirst(store.preferencesFlow) { $0.sortsBySource[.LOCAL] == nil }
      #expect(value.sortsBySource[.LOCAL] == nil)
      #expect((value.sortsBySource[.LOCAL] ?? defaultLibrarySortMode) == defaultLibrarySortMode)
    }
  }
  @Test("persists custom filter panel order per source") func panels() async throws {
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      let panels: [LibraryFilterPanel] = [.Format, .Tag, .Language]
      try await store.setFilterPanels(sourceType: .KAVITA, panels: panels)
      #expect(
        try await libraryFirst(store.preferencesFlow) { $0.filterPanelsBySource[.KAVITA] == panels }
          .filterPanelsBySource[.KAVITA] == panels)
    }
  }
  @Test("normalizes persisted grid cell size") func normalizesSize() async throws {
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      try await store.setGridCellSizeDp(gridCellSizeDp: 149)
      #expect(
        try await libraryFirst(store.preferencesFlow) { $0.gridCellSizeDp == 140 }.gridCellSizeDp
          == 140)
      #expect(
        loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup).gridCellSizeDp
          == 140)
    }
  }
  @Test("default grid cell size is not stored explicitly") func defaultSize() async throws {
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      try await store.setGridCellSizeDp(gridCellSizeDp: 140)
      _ = try await libraryFirst(store.preferencesFlow) { $0.gridCellSizeDp == 140 }
      // Adapted for the iPhone default (layout.md).
      try await store.setGridCellSizeDp(gridCellSizeDp: defaultLibraryGridCellSizeDp)
      #expect(
        try await libraryFirst(store.preferencesFlow) {
          $0.gridCellSizeDp == defaultLibraryGridCellSizeDp
        }.gridCellSizeDp == defaultLibraryGridCellSizeDp)
      #expect(
        UserDefaults(suiteName: fixture.startupSuite)?.object(forKey: "library_grid_cell_size_dp")
          == nil)
    }
  }
  @Test("persists fade read items preference") func fade() async throws {
    try await withLibraryStore { fixture in
      let store = try await fixture.readyStore()
      try await store.setFadeReadItems(fadeReadItems: true)
      #expect(try await libraryFirst(store.preferencesFlow) { $0.fadeReadItems }.fadeReadItems)
      #expect(
        loadStartupLibraryBrowsePreferences(startupPreferences: fixture.startup).fadeReadItems)
    }
  }
  @Test("io fallback retries and resumes preferences observation") func retry() async throws {
    try await withLibraryStore { fixture in
      let data = LibraryControlledDataStore(replayAfterFirstCollection: true)
      let store = UserDefaultsLibraryBrowsePreferencesStore(
        dataStore: data, startupPreferences: fixture.startup, scope: fixture.scope,
        ioRetryDelayMillis: 0)
      _ = try await libraryFirst(data.collections) { $0 == 1 }
      data.fail()
      try await store.setSortMode(sourceType: .LOCAL, sortMode: .TITLE)
      #expect(
        try await libraryFirst(store.preferencesFlow) { $0.sortsBySource[.LOCAL] == .TITLE }
          .sortsBySource[.LOCAL] == .TITLE)
    }
  }
  @Test("startup cache seeds initial preferences before datastore emits") func startup()
    async throws
  {
    try await withLibraryStore { fixture in
      let seeded = LibraryBrowsePreferences(
        filtersBySource: [
          .LOCAL: LibraryFilterState(
            formats: [.EPUB], pages: LibraryPageRange(max: 50), authors: ["Ursula K. Le Guin"])
        ], sortsBySource: [.LOCAL: .TITLE], filterPanelsBySource: [.GRIMMORY: [.Format, .Tag]],
        gridCellSizeDp: 140)
      writeStartupLibraryBrowsePreferences(startupPreferences: fixture.startup, preferences: seeded)
      let store = UserDefaultsLibraryBrowsePreferencesStore(
        dataStore: LibraryControlledDataStore(), startupPreferences: fixture.startup,
        scope: fixture.scope)
      #expect(store.preferencesFlow.value == seeded)
    }
  }
}
func withLibraryStore(_ body: (LibraryStoreFixture) async throws -> Void) async throws {
  let fixture = LibraryStoreFixture()
  do { try await body(fixture) } catch {
    await fixture.clean()
    throw error
  }
  await fixture.clean()
}

/// First collection stays silent until failed. Later collections can replay and
/// observe edits, as the Kotlin recovering DataStore's MutableStateFlow does.
final class LibraryControlledDataStore: PreferencesDataStore {
  private struct State {
    var snapshot = PreferencesSnapshot()
    var collectionCount = 0
    var observers: [UUID: AsyncThrowingStream<PreferencesSnapshot, any Error>.Continuation] = [:]
  }
  private let state = Mutex(State())
  let collections = CurrentValueFlow(0)
  private let replayAfterFirstCollection: Bool
  init(replayAfterFirstCollection: Bool = false) {
    self.replayAfterFirstCollection = replayAfterFirstCollection
  }
  var data: ModelFlow<PreferencesSnapshot> {
    ModelFlow { [self] in
      AsyncThrowingStream { continuation in
        let id = UUID()
        let count = state.withLock {
          $0.collectionCount += 1
          $0.observers[id] = continuation
          if replayAfterFirstCollection && $0.collectionCount > 1 {
            continuation.yield($0.snapshot)
          }
          return $0.collectionCount
        }
        continuation.onTermination = { [weak self] _ in
          _ = self?.state.withLockIfAvailable { $0.observers[id] = nil }
        }
        collections.set(count)
      }
    }
  }
  var snapshot: PreferencesSnapshot { state.withLock { $0.snapshot } }
  func fail(_ error: any Error = PreferencesIOError()) {
    let observers = state.withLock { value in
      let result = Array(value.observers.values)
      value.observers.removeAll()
      return result
    }
    for observer in observers { observer.finish(throwing: error) }
  }
  func emit(_ snapshot: PreferencesSnapshot) {
    state.withLock {
      $0.snapshot = snapshot
      $0.observers = $0.observers.filter { _, observer in
        if case .terminated = observer.yield(snapshot) { return false }
        return true
      }
    }
  }
  func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws {
    try Task.checkCancellation()
    try state.withLock {
      var mutable = MutablePreferences($0.snapshot)
      try mutation(&mutable)
      $0.snapshot = mutable.snapshot
      if replayAfterFirstCollection && $0.collectionCount > 1 {
        $0.observers = $0.observers.filter { _, observer in
          if case .terminated = observer.yield(mutable.snapshot) { return false }
          return true
        }
      }
    }
  }
}
