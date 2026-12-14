import CoreCommon
import CoreModel
import Testing

@testable import FeatureReaderPreferences

struct ReaderPageNumberPreferencesStoreTest {
  @Test("page number is visible until turned off")
  func visibility() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let store = UserDefaultsReaderPageNumberPreferencesStore(
      dataStore: fixture.dataStore, scope: fixture.scope)
    #expect(store.isVisibleFlow.value)
    store.setVisible(visible: false)
    #expect(try await firstValue(store.isVisibleFlow) { !$0 } == false)
  }
  @Test("saved choice is read back by a new store")
  func reopened() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    UserDefaultsReaderPageNumberPreferencesStore(dataStore: fixture.dataStore, scope: fixture.scope)
      .setVisible(visible: false)
    let reopened = UserDefaultsReaderPageNumberPreferencesStore(
      dataStore: fixture.dataStore, scope: fixture.scope)
    #expect(try await firstValue(reopened.isVisibleFlow) { !$0 } == false)
  }
  @Test("IO fallback emits the default then resumes observation")
  func ioRetry() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsReaderPageNumberPreferencesStore(
      dataStore: data, scope: scope, ioRetryDelayMillis: 0)
    data.emit(PreferencesSnapshot(["page_number_visible": .boolean(false)]))
    _ = try await firstValue(store.isVisibleFlow) { !$0 }
    data.fail()
    _ = try await firstValue(data.collections) { $0 == 2 }
    #expect(store.isVisibleFlow.value)
    data.emit(PreferencesSnapshot(["page_number_visible": .boolean(false)]))
    #expect(try await firstValue(store.isVisibleFlow) { !$0 } == false)
  }
}
