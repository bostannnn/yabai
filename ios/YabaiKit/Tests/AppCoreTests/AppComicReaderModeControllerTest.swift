import AppCore
import CoreCommon
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import FeatureReaderPreferences
import Testing

struct AppComicReaderModeControllerTest {
  @Test func libraryReaderModeChangeClearsRedundantChildOverrides() async throws {
    let item = towerOfGod
    let preferencesStore = TestModePreferences()
    try await preferencesStore.setLibraryMode(libraryId: item.libraryId, mode: .paged)
    try await preferencesStore.setSeriesModeOverride(
      seriesKey: "\(item.libraryId)::Tower of God", mode: .verticalScroll)
    let harness = try ReaderPersistenceHarness()
    let sessionStore = harness.store
    sessionStore.updateSession(
      item: item, pageCount: nil, preferences: [ComicsReaderModeKey: ComicReaderMode.verticalScroll.rawValue])
    let controller = AppComicReaderModeController(
      preferencesStore: preferencesStore, readerSessionStore: sessionStore,
      readableItemRepository: ComicTestCatalog([item]))
    let observation = Task { await controller.observePreferences { _ in } }
    defer { observation.cancel(); harness.scope.cancel() }
    controller.onLibraryModeSelected(scope: harness.scope, libraryId: item.libraryId, mode: .verticalScroll)
    try await waitForReaderValue {
      preferencesStore.preferencesFlow.value.seriesModesByKey.isEmpty
        && sessionStore.getSession(item: item)?.preferences[ComicsReaderModeKey] == ""
    }
    let preferences = preferencesStore.preferencesFlow.value
    #expect(preferences.libraryModesById[item.libraryId] == .verticalScroll)
    #expect(preferences.seriesModesByKey.isEmpty)
    #expect(sessionStore.getSession(item: item)?.preferences[ComicsReaderModeKey] == "")
    observation.cancel()
    await observation.value
    try await harness.drain()
  }
}
