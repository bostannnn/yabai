import CoreCommon
import CoreModel
import Testing

@testable import FeatureReaderPreferences

struct ComicReaderModePreferencesStoreTest {
  @Test("removed source IDs remain opaque stored preference keys without crashing")
  func removedSourceKeysArePreserved() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let library = "stump:library:1"
    let series = "stump:library:1::Series"
    let raw = PreferencesSnapshot([
      "library_mode." + encodeComicPreferenceId(library): .string(ComicReaderMode.verticalScroll.rawValue),
      "series_mode." + encodeComicPreferenceId(series): .string(ComicReaderMode.verticalScroll.rawValue),
    ])
    try await fixture.dataStore.edit { preferences in
      for (key, value) in raw.values { preferences[key] = value }
    }
    let store = UserDefaultsComicReaderModePreferencesStore(dataStore: fixture.dataStore, scope: fixture.scope)
    let value = try await firstValue(store.preferencesFlow) { $0.libraryModesById[library] != nil }
    #expect(value.libraryModesById[library] == .verticalScroll)
    #expect(value.seriesModesByKey[series] == .verticalScroll)
    var iterator = fixture.dataStore.data.makeAsyncIterator()
    #expect(try await iterator.next() == raw)
  }
  @Test("store reports hydrated after first DataStore value")
  func hydration() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsComicReaderModePreferencesStore(dataStore: data, scope: scope)
    #expect(!store.isHydratedFlow.value)
    data.emit(PreferencesSnapshot())
    #expect(try await firstValue(store.isHydratedFlow, where: { $0 }))
  }
  @Test("store persists library and series modes")
  func persistence() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let store = UserDefaultsComicReaderModePreferencesStore(
      dataStore: fixture.dataStore, scope: fixture.scope)
    try await store.setLibraryMode(libraryId: "kavita:library:webtoons", mode: .verticalScroll)
    try await store.setSeriesModeOverride(
      seriesKey: "kavita:library:webtoons::Tower of God", mode: .paged)
    let preferences = try await firstValue(store.preferencesFlow) {
      !$0.libraryModesById.isEmpty && !$0.seriesModesByKey.isEmpty
    }
    #expect(preferences.libraryModesById["kavita:library:webtoons"] == .verticalScroll)
    #expect(preferences.seriesModesByKey["kavita:library:webtoons::Tower of God"] == .paged)
  }
  @Test("store removes series override when null is saved")
  func removal() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let store = UserDefaultsComicReaderModePreferencesStore(
      dataStore: fixture.dataStore, scope: fixture.scope)
    let key = "kavita:library:webtoons::Solo Leveling"
    try await store.setSeriesModeOverride(seriesKey: key, mode: .verticalScroll)
    _ = try await firstValue(store.preferencesFlow) { $0.seriesModesByKey[key] != nil }
    try await store.setSeriesModeOverride(seriesKey: key, mode: nil)
    let preferences = try await firstValue(store.preferencesFlow) {
      $0.seriesModesByKey[key] == nil
    }
    #expect(preferences.seriesModesByKey.isEmpty)
  }
  @Test("IO error hydrates empty preferences, retries, and resumes observation")
  func ioRetry() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsComicReaderModePreferencesStore(
      dataStore: data, scope: scope, ioRetryDelayMillis: 0)
    _ = try await firstValue(data.collections) { $0 == 1 }
    data.fail()
    _ = try await firstValue(data.collections) { $0 == 2 }
    #expect(store.isHydratedFlow.value)
    #expect(store.preferencesFlow.value == ComicReaderModePreferences())
    data.emit(
      PreferencesSnapshot([
        "library_mode." + encodeComicPreferenceId("library"): .string(
          ComicReaderMode.verticalScroll.rawValue)
      ]))
    let recovered = try await firstValue(store.preferencesFlow) {
      $0.libraryModesById["library"] == .verticalScroll
    }
    #expect(recovered.libraryModesById["library"] == .verticalScroll)
  }
}
