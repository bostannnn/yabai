import CoreCommon
import CoreModel
import Testing

@testable import FeatureReaderPreferences

struct ReaderPageColorPreferencesStoreTest {
  @Test("nothing is picked until a book picks a colour")
  func firstPick() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let store = UserDefaultsReaderPageColorPreferencesStore(
      dataStore: fixture.dataStore, scope: fixture.scope)
    #expect(try await firstValue(store.pickFlow) { $0.isLoaded }.name == nil)
    store.setLastPicked(name: "Sepia")
    #expect(try await firstValue(store.pickFlow) { $0.name != nil }.name == "Sepia")
  }
  @Test("the last pick is read back by a new store")
  func reopened() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    UserDefaultsReaderPageColorPreferencesStore(dataStore: fixture.dataStore, scope: fixture.scope)
      .setLastPicked(name: "Dusk")
    let reopened = UserDefaultsReaderPageColorPreferencesStore(
      dataStore: fixture.dataStore, scope: fixture.scope)
    #expect(try await firstValue(reopened.pickFlow) { $0.name != nil }.name == "Dusk")
  }
  @Test("IO fallback loads an empty pick then resumes observation")
  func ioRetry() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsReaderPageColorPreferencesStore(
      dataStore: data, scope: scope, ioRetryDelayMillis: 0)
    #expect(store.pickFlow.value == ReaderPageColorPick(name: nil, isLoaded: false))
    _ = try await firstValue(data.collections) { $0 == 1 }
    data.fail()
    _ = try await firstValue(data.collections) { $0 == 2 }
    #expect(store.pickFlow.value == ReaderPageColorPick(name: nil, isLoaded: true))
    data.emit(PreferencesSnapshot(["last_picked": .string("Sepia")]))
    #expect(try await firstValue(store.pickFlow) { $0.name == "Sepia" }.isLoaded)
  }
}
