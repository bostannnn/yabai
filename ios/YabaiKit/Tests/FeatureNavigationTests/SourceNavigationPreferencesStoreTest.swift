import CoreCommon
import CoreModel
import Testing

@testable import FeatureNavigation

struct SourceNavigationPreferencesStoreTest {
  @Test("data store persists source order for startup cache reads")
  func startupPersistence() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let store = UserDefaultsSourceNavigationPreferencesStore(
      dataStore: fixture.dataStore, startupPreferences: fixture.startup, scope: fixture.scope)
    try await store.setSourceOrder(sourceOrder: [.LOCAL, .KAVITA, .GRIMMORY])
    #expect(
      try await firstValue(store.preferencesFlow) { $0.sourceOrder.first == .LOCAL }.sourceOrder
        == [.LOCAL, .KAVITA, .GRIMMORY])
    #expect(
      loadStartupSourceNavigationPreferences(startupPreferences: fixture.startup).sourceOrder == [
        .LOCAL, .KAVITA, .GRIMMORY,
      ])
  }
  @Test("startup cache normalizes missing sources")
  func startupNormalization() {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    fixture.startup.putStringCommitted("LOCAL,KAVITA", forKey: KEY_SOURCE_ORDER)
    #expect(
      loadStartupSourceNavigationPreferences(startupPreferences: fixture.startup).sourceOrder == [
        .LOCAL, .KAVITA, .GRIMMORY,
      ])
  }
  @Test("source parsing trims Kotlin whitespace, removes duplicates and compares literal names")
  func sourceParsing() {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    fixture.startup.putStringCommitted(
      " KAVITA, LOCAL,STUMP, GRIMMORY, GRIMMORY ,unknown ", forKey: KEY_SOURCE_ORDER)
    #expect(
      loadStartupSourceNavigationPreferences(startupPreferences: fixture.startup).sourceOrder == [
        .LOCAL, .GRIMMORY, .KAVITA,
      ])
  }
  @Test("stored STUMP order is ignored by live preferences without rewriting disk")
  func removedSourceLiveOrder() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let raw = "STUMP,LOCAL,GRIMMORY,KAVITA"
    try await fixture.dataStore.edit { $0[KEY_SOURCE_ORDER] = .string(raw) }
    let store = UserDefaultsSourceNavigationPreferencesStore(
      dataStore: fixture.dataStore, startupPreferences: fixture.startup, scope: fixture.scope)
    let value = try await firstValue(store.preferencesFlow) { $0.sourceOrder.first == .LOCAL }
    #expect(value.sourceOrder == [.LOCAL, .GRIMMORY, .KAVITA])
    var iterator = fixture.dataStore.data.makeAsyncIterator()
    #expect(try await iterator.next()?.string(KEY_SOURCE_ORDER) == raw)
  }
  @Test("io fallback retries and resumes preferences observation")
  func ioRetry() async throws {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    fixture.startup.putStringCommitted("LOCAL,KAVITA,GRIMMORY", forKey: KEY_SOURCE_ORDER)
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsSourceNavigationPreferencesStore(
      dataStore: data, startupPreferences: fixture.startup, scope: fixture.scope,
      ioRetryDelayMillis: 0)
    #expect(store.preferencesFlow.value.startupSource == .LOCAL)
    _ = try await firstValue(data.collections) { $0 == 1 }
    fixture.startup.putStringCommitted("GRIMMORY,KAVITA,LOCAL", forKey: KEY_SOURCE_ORDER)
    data.fail()
    #expect(
      try await firstValue(store.preferencesFlow) { $0.startupSource == .GRIMMORY }.startupSource
        == .GRIMMORY)
    data.emit(PreferencesSnapshot([KEY_SOURCE_ORDER: .string("LOCAL,KAVITA,GRIMMORY")]))
    #expect(
      try await firstValue(store.preferencesFlow) { $0.startupSource == .LOCAL }.startupSource
        == .LOCAL)
  }
  @Test("connected source snapshots distinguish unknown and empty and store ordinal order")
  func connectedSources() {
    let fixture = StoreFixture()
    defer { fixture.clean() }
    let data = FlowBackedPreferencesDataStore()
    let store = UserDefaultsSourceNavigationPreferencesStore(
      dataStore: data, startupPreferences: fixture.startup, scope: fixture.scope)
    let coordinator = SourceNavigationStateCoordinator(preferencesStore: store)
    #expect(store.lastConnectedSources() == nil)
    coordinator.persistConnectedSources(sources: [.GRIMMORY, .KAVITA])
    #expect(fixture.startup.getString(KEY_CONNECTED_SOURCES) == "KAVITA,GRIMMORY")
    #expect(coordinator.restoreState().lastConnectedSources == [.KAVITA, .GRIMMORY])
    store.setLastConnectedSources(sources: [])
    #expect(store.lastConnectedSources() == [])
    fixture.startup.putStringApplied(
      " STUMP,unknown,STUMP, GRIMMORY,GRIMMORY ", forKey: KEY_CONNECTED_SOURCES)
    #expect(Array(store.lastConnectedSources() ?? []) == [.GRIMMORY])
  }
  @Test("source-order writes commit synchronously and connections use apply")
  func commitVersusApply() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let startup = RecordingStartupPreferences()
    let store = UserDefaultsSourceNavigationPreferencesStore(
      dataStore: SilentEditingDataStore(), startupPreferences: startup, scope: scope)
    try await store.setSourceOrder(sourceOrder: [.LOCAL])
    #expect(startup.commits.value == 1)
    #expect(startup.applies.value == 0)
    #expect(
      loadStartupSourceNavigationPreferences(startupPreferences: startup).startupSource == .LOCAL)
    // The edit updates the startup cache; only collected data updates the public StateFlow.
    #expect(store.preferencesFlow.value.startupSource == .KAVITA)
    store.setLastConnectedSources(sources: [.GRIMMORY])
    #expect(startup.applies.value == 1)
    #expect(startup.commits.value == 1)
  }
}

private final class RecordingStartupPreferences: StartupPreferences {
  let values = CurrentValueFlow<ModelStringMap<String>>([:])
  let commits = CurrentValueFlow(0)
  let applies = CurrentValueFlow(0)
  func getString(_ key: String) -> String? { values.value[key] }
  private let typedValues = CurrentValueFlow<ModelStringMap<PreferenceValue>>([:])
  func getInt(_ key: String) -> Int32? { PreferencesSnapshot(typedValues.value).int(key) }
  func getBoolean(_ key: String) -> Bool? { PreferencesSnapshot(typedValues.value).boolean(key) }
  @discardableResult func commit(_ edit: StartupPreferencesEdit) -> Bool {
    for change in edit.changes {
      switch change {
      case .putString(let key, let value):
        values.update { $0[key] = value }; typedValues.update { $0[key] = nil }
      case .putInt(let key, let value):
        values.update { $0[key] = nil }; typedValues.update { $0[key] = .int(value) }
      case .putBoolean(let key, let value):
        values.update { $0[key] = nil }; typedValues.update { $0[key] = .boolean(value) }
      case .remove(let key):
        values.update { $0[key] = nil }; typedValues.update { $0[key] = nil }
      }
    }
    commits.update { $0 += 1 }
    return true
  }

  func putStringCommitted(_ value: String, forKey key: String) -> Bool {
    values.update { $0[key] = value }
    commits.update { $0 += 1 }
    return true
  }
  func putStringApplied(_ value: String, forKey key: String) {
    values.update { $0[key] = value }
    applies.update { $0 += 1 }
  }
}
private struct SilentEditingDataStore: PreferencesDataStore {
  var data: ModelFlow<PreferencesSnapshot> { ModelFlow { AsyncThrowingStream { _ in } } }
  func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws {
    var preferences = MutablePreferences()
    try mutation(&preferences)
  }
}
