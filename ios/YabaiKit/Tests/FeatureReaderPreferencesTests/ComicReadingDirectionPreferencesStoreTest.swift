import CoreCommon
import CoreModel
import Testing

@testable import FeatureReaderPreferences

struct ComicReadingDirectionPreferencesStoreTest {
  @Test("removed source IDs remain opaque stored preference keys without crashing")
  func removedSourceKeysArePreserved() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let library = "stump:library:1"
    let series = "stump:library:1::Series"
    let raw = PreferencesSnapshot([
      "library_direction." + encodeComicPreferenceId(library): .string(ComicReadingDirection.rtl.rawValue),
      "series_direction." + encodeComicPreferenceId(series): .string(ComicReadingDirection.rtl.rawValue),
    ])
    try await fixture.dataStore.edit { preferences in
      for (key, value) in raw.values { preferences[key] = value }
    }
    let store = UserDefaultsComicReadingDirectionPreferencesStore(dataStore: fixture.dataStore, scope: fixture.scope)
    let value = try await firstValue(store.preferencesFlow) { $0.libraryDirectionsById[library] != nil }
    #expect(value.libraryDirectionsById[library] == .rtl)
    #expect(value.seriesDirectionsByKey[series] == .rtl)
    var iterator = fixture.dataStore.data.makeAsyncIterator()
    #expect(try await iterator.next() == raw)
  }
  @Test("store reports hydrated after first DataStore value")
  func hydration() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsComicReadingDirectionPreferencesStore(dataStore: data, scope: scope)
    #expect(!store.isHydratedFlow.value)
    data.emit(PreferencesSnapshot())
    #expect(try await firstValue(store.isHydratedFlow, where: { $0 }))
  }
  @Test("store persists library and series directions")
  func persistence() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let store = UserDefaultsComicReadingDirectionPreferencesStore(
      dataStore: fixture.dataStore, scope: fixture.scope)
    try await store.setLibraryDirection(libraryId: "kavita:library:comics", direction: .rtl)
    try await store.setSeriesDirectionOverride(
      seriesKey: "kavita:library:comics::Akira", direction: .ltr)
    let preferences = try await firstValue(store.preferencesFlow) {
      !$0.libraryDirectionsById.isEmpty && !$0.seriesDirectionsByKey.isEmpty
    }
    #expect(preferences.libraryDirectionsById["kavita:library:comics"] == .rtl)
    #expect(preferences.seriesDirectionsByKey["kavita:library:comics::Akira"] == .ltr)
  }
  @Test("store removes series override when null is saved")
  func removal() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let store = UserDefaultsComicReadingDirectionPreferencesStore(
      dataStore: fixture.dataStore, scope: fixture.scope)
    let key = "kavita:library:manga::Berserk"
    try await store.setSeriesDirectionOverride(seriesKey: key, direction: .rtl)
    _ = try await firstValue(store.preferencesFlow) { $0.seriesDirectionsByKey[key] != nil }
    try await store.setSeriesDirectionOverride(seriesKey: key, direction: nil)
    let preferences = try await firstValue(store.preferencesFlow) {
      $0.seriesDirectionsByKey[key] == nil
    }
    #expect(preferences.seriesDirectionsByKey.isEmpty)
  }
  @Test("IO error hydrates empty preferences, retries, and resumes observation")
  func ioRetry() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsComicReadingDirectionPreferencesStore(
      dataStore: data, scope: scope, ioRetryDelayMillis: 0)
    _ = try await firstValue(data.collections) { $0 == 1 }
    data.fail()
    _ = try await firstValue(data.collections) { $0 == 2 }
    #expect(store.isHydratedFlow.value)
    #expect(store.preferencesFlow.value == ComicReadingDirectionPreferences())
    data.emit(
      PreferencesSnapshot([
        "library_direction." + encodeComicPreferenceId("library"): .string(
          ComicReadingDirection.rtl.rawValue)
      ]))
    let recovered = try await firstValue(store.preferencesFlow) {
      $0.libraryDirectionsById["library"] == .rtl
    }
    #expect(recovered.libraryDirectionsById["library"] == .rtl)
  }
}
