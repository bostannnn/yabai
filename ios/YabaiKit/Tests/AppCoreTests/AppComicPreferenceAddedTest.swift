import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

private final class DelayedComicData: PreferencesDataStore {
  let snapshots = AsyncThrowingStream<PreferencesSnapshot, any Error>.makeStream()
  let failFirst = CurrentValueFlow(false)
  var data: ModelFlow<PreferencesSnapshot> {
    ModelFlow { [self] in
      if failFirst.value {
        failFirst.set(false)
        return AsyncThrowingStream { $0.finish(throwing: PreferencesIOError()) }
      }
      return snapshots.stream
    }
  }
  func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws {
    var values = MutablePreferences()
    try mutation(&values)
    snapshots.continuation.yield(values.snapshot)
  }
}

struct AppComicPreferenceAddedTest {
  @Test(arguments: [false, true])
  func directionSurvivesDelayedPreferences(retry: Bool) async throws {
    let h = try ReaderPersistenceHarness()
    let data = DelayedComicData()
    data.failFirst.set(retry)
    let store = UserDefaultsComicReadingDirectionPreferencesStore(
      dataStore: data, scope: h.scope, ioRetryDelayMillis: 0)
    h.store.updateSession(item: akiraIssue, preferences: [ComicsReadingDirectionKey: "LTR"])
    let controller = AppComicReadingDirectionController(
      preferencesStore: store, readerSessionStore: h.store, readableItemRepository: ComicTestCatalog([akiraIssue]))
    let published = ReaderTestGate()
    let job = Task { await controller.observePreferences { _ in published.open() } }
    defer { job.cancel(); h.scope.cancel() }
    try await published.wait()
    try await Task.sleep(for: .milliseconds(50))
    try await store.setLibraryDirection(libraryId: akiraIssue.libraryId, direction: .rtl)
    try await waitForReaderValue { store.preferencesFlow.value.libraryDirectionsById[akiraIssue.libraryId] == .rtl }
    #expect(h.store.getSession(item: akiraIssue)?.preferences[ComicsReadingDirectionKey] == "LTR")
    try await store.setLibraryDirection(libraryId: akiraIssue.libraryId, direction: .ltr)
    try await waitForReaderValue { h.store.getSession(item: akiraIssue)?.preferences[ComicsReadingDirectionKey] == "" }
  }

  @Test(arguments: [false, true])
  func modeSurvivesDelayedPreferences(retry: Bool) async throws {
    let h = try ReaderPersistenceHarness()
    let data = DelayedComicData()
    data.failFirst.set(retry)
    let store = UserDefaultsComicReaderModePreferencesStore(
      dataStore: data, scope: h.scope, ioRetryDelayMillis: 0)
    h.store.updateSession(item: akiraIssue, preferences: [ComicsReaderModeKey: "Paged"])
    let controller = AppComicReaderModeController(
      preferencesStore: store, readerSessionStore: h.store, readableItemRepository: ComicTestCatalog([akiraIssue]))
    let published = ReaderTestGate()
    let job = Task { await controller.observePreferences { _ in published.open() } }
    defer { job.cancel(); h.scope.cancel() }
    try await published.wait()
    try await Task.sleep(for: .milliseconds(50))
    try await store.setLibraryMode(libraryId: akiraIssue.libraryId, mode: .verticalScroll)
    try await waitForReaderValue { store.preferencesFlow.value.libraryModesById[akiraIssue.libraryId] == .verticalScroll }
    #expect(h.store.getSession(item: akiraIssue)?.preferences[ComicsReaderModeKey] == "Paged")
    try await store.setLibraryMode(libraryId: akiraIssue.libraryId, mode: .paged)
    try await waitForReaderValue { h.store.getSession(item: akiraIssue)?.preferences[ComicsReaderModeKey] == "" }
  }

  @Test func p1ModeWritesKeepLastLibraryAndSeriesChoices() async throws {
    let harness = try ReaderPersistenceHarness()
    defer { harness.scope.cancel() }
    let store = TestModePreferences(delaying: .verticalScroll)
    let controller = AppComicReaderModeController(
      preferencesStore: store, readerSessionStore: harness.store, readableItemRepository: ComicTestCatalog())
    let library = akiraIssue.libraryId
    controller.onLibraryModeSelected(scope: harness.scope, libraryId: library, mode: .verticalScroll)
    controller.onLibraryModeSelected(scope: harness.scope, libraryId: library, mode: .paged)
    try await harness.drain()
    #expect(store.preferencesFlow.value.libraryModesById[library] == .paged)

    let key = try #require(towerOfGod.comicSeriesPreferenceKey())
    controller.onSeriesModeSelected(scope: harness.scope, item: towerOfGod, mode: .verticalScroll)
    controller.onSeriesModeSelected(scope: harness.scope, item: towerOfGod, mode: .paged)
    try await harness.drain()
    #expect(store.preferencesFlow.value.seriesModesByKey[key] == nil)
  }

  @Test func p1DirectionWritesKeepLastLibraryAndSeriesChoices() async throws {
    let harness = try ReaderPersistenceHarness()
    defer { harness.scope.cancel() }
    let store = TestDirectionPreferences(delaying: .rtl)
    let controller = AppComicReadingDirectionController(
      preferencesStore: store, readerSessionStore: harness.store, readableItemRepository: ComicTestCatalog())
    let library = akiraIssue.libraryId
    controller.onLibraryDirectionSelected(scope: harness.scope, libraryId: library, direction: .rtl)
    controller.onLibraryDirectionSelected(scope: harness.scope, libraryId: library, direction: .ltr)
    try await harness.drain()
    #expect(store.preferencesFlow.value.libraryDirectionsById[library] == .ltr)

    let key = try #require(towerOfGod.comicSeriesPreferenceKey())
    controller.onSeriesDirectionSelected(scope: harness.scope, item: towerOfGod, direction: .rtl)
    controller.onSeriesDirectionSelected(scope: harness.scope, item: towerOfGod, direction: .ltr)
    try await harness.drain()
    #expect(store.preferencesFlow.value.seriesDirectionsByKey[key] == nil)
  }

  @Test func p2CancelPendingPublicationKeepsVisibleDirection() async throws {
    let harness = try ReaderPersistenceHarness()
    let store = TestDirectionPreferences()
    let library = akiraIssue.libraryId
    try await store.setLibraryDirection(libraryId: library, direction: .ltr)
    let controller = AppComicReadingDirectionController(
      preferencesStore: store, readerSessionStore: harness.store, readableItemRepository: ComicTestCatalog())
    let shown = CurrentValueFlow(AppUiState())
    let observation = Task {
      await controller.observePreferences { transform in
        #expect(!Task.isCancelled)
        shown.update { $0 = transform($0) }
      }
    }
    defer { observation.cancel(); harness.scope.cancel() }
    try await waitForReaderValue {
      shown.value.comicReadingDirectionPreferences.libraryDirectionsById[library] == .ltr
    }
    await MainActor.run {
      store.preferencesFlow.update { $0.libraryDirectionsById[library] = .rtl }
      // Keep the main actor occupied while the collector queues the RTL publication.
      Thread.sleep(forTimeInterval: 0.03)
      observation.cancel()
    }
    await observation.value
    #expect(shown.value.comicReadingDirectionPreferences.libraryDirectionsById[library] == .ltr)
  }

  @Test func runningObserversReconcileCatalogThenPreferenceThenSessionChanges() async throws {
    let harness = try ReaderPersistenceHarness()
    let catalog = ComicTestCatalog()
    let modes = TestModePreferences()
    let directions = TestDirectionPreferences()
    let item = akiraIssue
    let key = try #require(item.comicSeriesPreferenceKey())
    // Redundant series entries let the test wait for both first plans with an empty catalog.
    try await modes.setSeriesModeOverride(seriesKey: key, mode: .paged)
    try await directions.setSeriesDirectionOverride(seriesKey: key, direction: .ltr)
    let session = harness.store
    session.updateSession(
      item: item, pageCount: 123,
      preferences: [ComicsReaderModeKey: "Paged", ComicsReadingDirectionKey: "LTR", "other": "keep"])
    let mode = AppComicReaderModeController(
      preferencesStore: modes, readerSessionStore: session, readableItemRepository: catalog)
    let direction = AppComicReadingDirectionController(
      preferencesStore: directions, readerSessionStore: session, readableItemRepository: catalog)
    let shown = CurrentValueFlow(AppUiState(topLevel: .Journal))
    let update: AppUiStateUpdater = { transform in shown.update { $0 = transform($0) } }
    let first = Task { await mode.observePreferences(updateState: update) }
    let second = Task { await direction.observePreferences(updateState: update) }
    defer {
      first.cancel()
      second.cancel()
      harness.scope.cancel()
    }
    try await waitForReaderValue {
      modes.preferencesFlow.value.seriesModesByKey.isEmpty
        && directions.preferencesFlow.value.seriesDirectionsByKey.isEmpty
    }
    func overridesAre(_ mode: String, _ direction: String) -> Bool {
      let prefs = session.getSession(item: item)?.preferences
      return prefs?[ComicsReaderModeKey] == mode && prefs?[ComicsReadingDirectionKey] == direction
    }
    #expect(overridesAre("Paged", "LTR"))
    catalog.emitItems([item])
    try await waitForReaderValue { overridesAre("", "") }

    session.updateSession(
      item: item, preferences: [ComicsReaderModeKey: "VerticalScroll", ComicsReadingDirectionKey: "RTL"])
    mode.onSeriesModeSelected(scope: harness.scope, item: item, mode: .verticalScroll)
    direction.onSeriesDirectionSelected(scope: harness.scope, item: item, direction: .rtl)
    try await waitForReaderValue {
      let state = shown.value
      return state.comicReaderModePreferences.seriesModesByKey[key] == .verticalScroll
        && state.comicReadingDirectionPreferences.seriesDirectionsByKey[key] == .rtl
        && overridesAre("", "")
    }
    #expect(shown.value.topLevel == .Journal)

    session.updateSession(
      item: item, preferences: [ComicsReaderModeKey: "VerticalScroll", ComicsReadingDirectionKey: "RTL"])
    try await waitForReaderValue { overridesAre("", "") }
    #expect(session.getSession(item: item)?.pageCount == 123)
    #expect(session.getSession(item: item)?.preferences["other"] == "keep")
    first.cancel()
    second.cancel()
    await first.value
    await second.value
    try await harness.drain()
  }

  @Test func seriesSelectionsUseContainerKeyAndClearValuesInheritedFromLibrary() async throws {
    let harness = try ReaderPersistenceHarness()
    defer { harness.scope.cancel() }
    let modes = TestModePreferences()
    let directions = TestDirectionPreferences()
    let catalog = ComicTestCatalog()
    let mode = AppComicReaderModeController(
      preferencesStore: modes, readerSessionStore: harness.store, readableItemRepository: catalog)
    let direction = AppComicReadingDirectionController(
      preferencesStore: directions, readerSessionStore: harness.store, readableItemRepository: catalog)
    let issue = towerOfGod
    let key = try #require(issue.seriesGroupKey())
    var series = issue
    series.id = try seriesContainerId(sourceType: issue.sourceType, seriesKey: key)
    series.remoteId = key
    try await modes.setLibraryMode(libraryId: issue.libraryId, mode: .verticalScroll)
    try await directions.setLibraryDirection(libraryId: issue.libraryId, direction: .rtl)
    func effectiveMode(_ item: ReadableItem) -> ComicReaderMode? {
      mode.effectiveSeriesMode(item: item, currentPreferences: modes.preferencesFlow.value)
    }
    func effectiveDirection(_ item: ReadableItem) -> ComicReadingDirection? {
      direction.effectiveSeriesDirection(item: item, currentPreferences: directions.preferencesFlow.value)
    }
    #expect(effectiveMode(issue) == nil)
    #expect(effectiveDirection(issue) == nil)
    mode.onSeriesModeSelected(scope: harness.scope, item: series, mode: .paged)
    direction.onSeriesDirectionSelected(scope: harness.scope, item: series, direction: .ltr)
    try await harness.drain()
    #expect(effectiveMode(series) == .paged)
    #expect(effectiveDirection(series) == .ltr)
    mode.onSeriesModeSelected(scope: harness.scope, item: series, mode: .verticalScroll)
    direction.onSeriesDirectionSelected(scope: harness.scope, item: series, direction: .rtl)
    try await harness.drain()
    #expect(modes.preferencesFlow.value.seriesModesByKey.isEmpty)
    #expect(directions.preferencesFlow.value.seriesDirectionsByKey.isEmpty)
    #expect(effectiveMode(series) == .verticalScroll)
    #expect(effectiveDirection(series) == .rtl)
    series.remoteId = " "
    #expect(effectiveMode(series) == nil)
    #expect(effectiveDirection(series) == nil)
    mode.onSeriesModeSelected(scope: harness.scope, item: series, mode: .paged)
    direction.onSeriesDirectionSelected(scope: harness.scope, item: series, direction: .ltr)
    try await harness.drain()
    #expect(modes.preferencesFlow.value.seriesModesByKey.isEmpty)
    #expect(directions.preferencesFlow.value.seriesDirectionsByKey.isEmpty)
  }

  @Test func failedCatalogCollectorLeavesPreferencePublicationRunning() async throws {
    let harness = try ReaderPersistenceHarness()
    let modes = TestModePreferences()
    let catalog = FailedCatalog()
    let controller = AppComicReaderModeController(
      preferencesStore: modes, readerSessionStore: harness.store, readableItemRepository: catalog)
    let shown = CurrentValueFlow(AppUiState())
    let job = Task {
      await controller.observePreferences { transform in shown.update { $0 = transform($0) } }
    }
    defer { job.cancel(); harness.scope.cancel() }
    try await waitForReaderValue { catalog.failed.value }
    try await modes.setLibraryMode(libraryId: "comics", mode: .verticalScroll)
    try await waitForReaderValue {
      shown.value.comicReaderModePreferences.libraryModesById["comics"] == .verticalScroll
    }
    job.cancel()
    await job.value
  }
}

private final class FailedCatalog: ReadableItemRepository {
  let failed = CurrentValueFlow(false)
  func getItems() -> [ReadableItem] { [] }
  func observeItems() -> ModelFlow<[ReadableItem]> {
    ModelFlow { [failed] in
      AsyncThrowingStream {
        $0.finish(throwing: PersistenceTestError.expected)
        failed.set(true)
      }
    }
  }
}
