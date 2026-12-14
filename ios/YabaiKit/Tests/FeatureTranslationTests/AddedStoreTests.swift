import CoreCommon
import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureTranslation

final class TestPreferencesDataStore: PreferencesDataStore {
  let flow = CurrentValueFlow(PreferencesSnapshot())
  var data: ModelFlow<PreferencesSnapshot> { flow.flow }
  func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws {
    var values = MutablePreferences(flow.value)
    try mutation(&values)
    flow.set(values.snapshot)
  }
}
final class SecretStorage: DeepLSecretStorage {
  struct State {
    var data: Data?
    var accounts: [String] = []
    var failRead = false
    var failWrite = false
    var failDelete = false
  }
  let state = Mutex(State())
  func read(account: String) throws -> Data? {
    try state.withLock {
      $0.accounts.append(account)
      if $0.failRead { throw TestError() }
      return $0.data
    }
  }
  func write(account: String, data: Data) throws {
    try state.withLock {
      $0.accounts.append(account)
      if $0.failWrite { throw TestError() }
      $0.data = data
    }
  }
  func delete(account: String) throws {
    try state.withLock {
      $0.accounts.append(account)
      if $0.failDelete { throw TestError() }
      $0.data = nil
    }
  }
}
struct AddedStoreTests {
  @Test func addedPreferencesRoundTripKeysDefaultsAndRemoval() async throws {
    let data = TestPreferencesDataStore()
    let scope = TaskScope()
    defer { scope.cancel() }
    let store = PreferencesTranslationPreferencesStore(store: data, scope: scope)
    #expect(try await store.current() == TranslationPreferences())
    try await store.update { _ in
      TranslationPreferences(
        targetLanguage: "ru", otherLanguage: "de", openOnSelect: false, provider: .DeepL)
    }
    #expect(data.flow.value.string("target_language") == "ru")
    #expect(data.flow.value.string("other_language") == "de")
    #expect(data.flow.value.boolean("open_on_select") == false)
    #expect(data.flow.value.string("provider") == "DeepL")
    #expect(
      try await store.current()
        == TranslationPreferences(
          targetLanguage: "ru", otherLanguage: "de", openOnSelect: false, provider: .DeepL))
    try await store.update {
      $0.copy {
        $0.targetLanguage = nil
        $0.otherLanguage = nil
      }
    }
    #expect(data.flow.value.values["target_language"] == nil)
    #expect(data.flow.value.values["other_language"] == nil)
    try await data.edit {
      $0["provider"] = .string("Unknown")
      $0["open_on_select"] = nil
    }
    #expect(try await store.current() == TranslationPreferences())
  }
  @Test func addedPreferencesCurrentDispatchesToConformingStore() async throws {
    let store: any TranslationPreferencesStore = MemoryPreferences(
      TranslationPreferences(targetLanguage: "de"))
    #expect(try await store.current().targetLanguage == "de")
    try await store.update { $0.copy { $0.targetLanguage = "ru" } }
    #expect(try await store.current().targetLanguage == "ru")
  }
  @Test func addedKeyStoreFailedReadAndInvalidUTF8ReadAsNoKey() async throws {
    let storage = SecretStorage()
    let store = SecureDeepLKeyStore(storage: SecretStorage())
    var empty = store.key.makeAsyncIterator()
    #expect(try await empty.next() == .some(nil))
    let failing = SecureDeepLKeyStore(storage: storage)
    storage.state.withLock { $0.failRead = true }
    var first = failing.key.makeAsyncIterator()
    #expect(try await first.next() == .some(nil))
    storage.state.withLock {
      $0.failRead = false
      $0.data = Data([0xff, 0xfe])
    }
    var second = failing.key.makeAsyncIterator()
    #expect(try await second.next() == .some(nil))
  }
  @Test func addedKeyStoreEmitsSubscriptionEverySaveAndClearAndUsesUTF8() async throws {
    let storage = SecretStorage()
    let scope = TaskScope()
    defer { scope.cancel() }
    let store = SecureDeepLKeyStore(storage: storage)
    var iterator = store.key.makeAsyncIterator()
    #expect(try await iterator.next() == .some(nil))
    try await store.save(key: "\u{00a0} secret:fx \n")
    #expect(try await iterator.next() == .some("secret:fx"))
    #expect(storage.state.withLock { $0.data } == Data("secret:fx".utf8))
    try await store.save(key: "secret:fx")
    #expect(try await iterator.next() == .some("secret:fx"))
    var another = store.key.makeAsyncIterator()
    #expect(try await another.next() == .some("secret:fx"))
    try await store.clear()
    #expect(try await iterator.next() == .some(nil))
    #expect(try await another.next() == .some(nil))
    #expect(storage.state.withLock { $0.accounts.allSatisfy { $0 == "deepl_key" } })
  }
  @Test func addedKeyStoreWriteAndDeleteErrorsPropagate() async throws {
    let storage = SecretStorage()
    let subject = SecureDeepLKeyStore(storage: storage)
    storage.state.withLock { $0.failWrite = true }
    await #expect(throws: TestError.self) { try await subject.save(key: "abc") }
    storage.state.withLock { $0.failWrite = false }
    try await subject.save(key: "abc")
    storage.state.withLock { $0.failDelete = true }
    await #expect(throws: TestError.self) { try await subject.clear() }
    #expect(storage.state.withLock { $0.data } == Data("abc".utf8))
  }
}
