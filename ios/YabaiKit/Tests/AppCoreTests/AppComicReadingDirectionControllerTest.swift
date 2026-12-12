import AppCore
import CoreCommon
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences
import Testing

struct AppComicReadingDirectionControllerTest {
  @Test func libraryDirectionChangeClearsRedundantChildOverrides() async throws {
    let item = akiraIssue
    let preferencesStore = TestDirectionPreferences()
    try await preferencesStore.setLibraryDirection(libraryId: item.libraryId, direction: .ltr)
    try await preferencesStore.setSeriesDirectionOverride(seriesKey: "\(item.libraryId)::Akira", direction: .rtl)
    let harness = try ReaderPersistenceHarness()
    let sessionStore = harness.store
    sessionStore.updateSession(
      item: item, pageCount: nil, preferences: [ComicsReadingDirectionKey: ComicReadingDirection.rtl.rawValue])
    let controller = AppComicReadingDirectionController(
      preferencesStore: preferencesStore, readerSessionStore: sessionStore,
      readableItemRepository: ComicTestCatalog([item]))
    let observation = Task { await controller.observePreferences { _ in } }
    defer { observation.cancel(); harness.scope.cancel() }
    controller.onLibraryDirectionSelected(scope: harness.scope, libraryId: item.libraryId, direction: .rtl)
    try await waitForReaderValue {
      preferencesStore.preferencesFlow.value.seriesDirectionsByKey.isEmpty
        && sessionStore.getSession(item: item)?.preferences[ComicsReadingDirectionKey] == ""
    }
    let preferences = preferencesStore.preferencesFlow.value
    #expect(preferences.libraryDirectionsById[item.libraryId] == .rtl)
    #expect(preferences.seriesDirectionsByKey.isEmpty)
    #expect(sessionStore.getSession(item: item)?.preferences[ComicsReadingDirectionKey] == "")
    observation.cancel()
    await observation.value
    try await harness.drain()
  }

  @Test("P3: reconcile RTL against the empty catalog before hydrating the hidden item")
  func libraryDirectionChangeReconcilesHiddenItemOverrideAfterItemsHydrate() async throws {
    let item = akiraIssue
    let catalog = ComicTestCatalog()
    let preferencesStore = TestDirectionPreferences()
    try await preferencesStore.setLibraryDirection(libraryId: item.libraryId, direction: .ltr)
    // Only the RTL plan can clear this other series, even with no visible items.
    let marker = "\(item.libraryId)::Other"
    try await preferencesStore.setSeriesDirectionOverride(seriesKey: marker, direction: .rtl)
    let harness = try ReaderPersistenceHarness()
    let sessionStore = harness.store
    sessionStore.updateSession(item: item, preferences: [ComicsReadingDirectionKey: ComicReadingDirection.rtl.rawValue])
    let controller = AppComicReadingDirectionController(
      preferencesStore: preferencesStore, readerSessionStore: sessionStore, readableItemRepository: catalog)
    let shown = CurrentValueFlow(AppUiState())
    let observation = Task {
      await controller.observePreferences { transform in shown.update { $0 = transform($0) } }
    }
    defer { observation.cancel(); harness.scope.cancel() }
    controller.onLibraryDirectionSelected(scope: harness.scope, libraryId: item.libraryId, direction: .rtl)
    try await waitForReaderValue {
      shown.value.comicReadingDirectionPreferences.libraryDirectionsById[item.libraryId] == .rtl
        && preferencesStore.preferencesFlow.value.seriesDirectionsByKey[marker] == nil
    }
    #expect(sessionStore.getSession(item: item)?.preferences[ComicsReadingDirectionKey] == ComicReadingDirection.rtl.rawValue)
    catalog.emitItems([item])
    try await waitForReaderValue { sessionStore.getSession(item: item)?.preferences[ComicsReadingDirectionKey] == "" }
    #expect(sessionStore.getSession(item: item)?.preferences[ComicsReadingDirectionKey] == "")
    observation.cancel()
    await observation.value
    try await harness.drain()
  }
}
