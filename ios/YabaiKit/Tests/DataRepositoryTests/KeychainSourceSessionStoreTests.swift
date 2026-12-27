import CoreModel
import CoreNetwork
import DataRepository
import Foundation
import Security
import Testing

struct KeychainSourceSessionStoreTests {
  private struct Session: Equatable, Sendable {
    var displayName = "Server"
    var accessToken = "access-token"
    var optionalSecret: String?
  }
  private func store(_ storage: MemorySecureStorage, failDecode: Bool = false) -> KeychainSourceSessionStore<Session> {
    KeychainSourceSessionStore(storage: storage, account: "test",
      saveErrorMessage: "Unable to save test credentials.", clearErrorMessage: "Unable to clear test credentials.",
      readSession: { decrypt in
        if failDecode { throw TestError("Invalid keystore entry.") }
        guard let display = decrypt("display_name"), let token = decrypt("access_token") else { return nil }
        return Session(displayName: display, accessToken: token, optionalSecret: decrypt("optional_secret"))
      }, writeSession: { ["display_name": $0.displayName, "access_token": $0.accessToken, "optional_secret": $0.optionalSecret] })
  }
  @Test("store saves reloads and clears encrypted session")
  func storeSavesReloadsAndClearsEncryptedSession() async throws {
    let storage = MemorySecureStorage()
    let session = Session()
    let store = store(storage)
    try await store.save(session: session)
    #expect(store.sessionFlow.value == session)
    let data = try #require(storage.state.value.values["test"])
    let map = try JSONDecoder().decode([String: String].self, from: data)
    #expect(map == ["display_name": "Server", "access_token": "access-token"])
    let reloaded = self.store(storage)
    #expect(reloaded.sessionFlow.value == session)
    try await reloaded.clear()
    #expect(reloaded.sessionFlow.value == nil)
    #expect(storage.state.value.values.isEmpty)
  }
  @Test("store removes persisted optional value when saving null")
  func storeRemovesPersistedOptionalValueWhenSavingNull() async throws {
    let storage = MemorySecureStorage()
    let store = store(storage)
    try await store.save(session: Session(optionalSecret: "secret"))
    let before = try #require(storage.state.value.values["test"])
    #expect(try JSONDecoder().decode([String: String].self, from: before)["optional_secret"] == "secret")
    try await store.save(session: Session())
    let after = try #require(storage.state.value.values["test"])
    #expect(try JSONDecoder().decode([String: String].self, from: after)["optional_secret"] == nil)
    #expect(store.sessionFlow.value == Session())
    #expect(self.store(storage).sessionFlow.value == Session())
  }
  @Test("store keeps persisted session when decrypt fails")
  func storeKeepsPersistedSessionWhenDecryptFails() async throws {
    let storage = MemorySecureStorage()
    try await store(storage).save(session: Session(optionalSecret: "secret"))
    let saved = storage.state.value.values
    #expect(store(storage, failDecode: true).sessionFlow.value == nil)
    #expect(storage.state.value.values == saved)
    #expect(store(storage).sessionFlow.value == Session(optionalSecret: "secret"))
  }
  @Test func storageReadFailureKeepsItem() async throws {
    let storage = MemorySecureStorage()
    try await store(storage).save(session: Session())
    let saved = storage.state.value.values
    storage.state.update { $0.failRead = true }
    #expect(store(storage).sessionFlow.value == nil)
    #expect(storage.state.value.values == saved)
    storage.state.update { $0.failRead = false }
    #expect(store(storage).sessionFlow.value == Session())
  }
  @Test(arguments: ["not-json", "{\"access_token\":12}", "{\"access_token\":null}"])
  func undecodableJSONKeepsItem(json: String) {
    let storage = MemorySecureStorage()
    storage.state.update { $0.values["test"] = Data(json.utf8) }
    #expect(store(storage).sessionFlow.value == nil)
    #expect(storage.state.value.values["test"] == Data(json.utf8))
  }
  @Test func failedSaveAndClearKeepMemoryAndPersistedItemAndAreRetryable() async throws {
    let storage = MemorySecureStorage()
    let store = store(storage)
    try await store.save(session: Session())
    let saved = storage.state.value.values
    storage.state.update { $0.failWrite = true; $0.failDelete = true }
    do { try await store.save(session: Session(accessToken: "replacement")); Issue.record("Expected failure") }
    catch {
      #expect(error.localizedDescription == "Unable to save test credentials.")
      #expect(isRetryableNetworkFailure(error))
    }
    do { try await store.clear(); Issue.record("Expected failure") }
    catch {
      #expect(error.localizedDescription == "Unable to clear test credentials.")
      #expect(isRetryableNetworkFailure(error))
    }
    #expect(store.sessionFlow.value == Session())
    #expect(storage.state.value.values == saved)
  }
  @Test @MainActor func storageWorkLeavesCallerActor() async throws {
    let storage = MemorySecureStorage()
    let store = store(storage)
    try await store.save(session: Session())
    try await store.clear()
    #expect(storage.state.value.writeOnMainThread == false)
    #expect(storage.state.value.deleteOnMainThread == false)
  }
  @Test func currentValueAndDistinctUpdates() async throws {
    let storage = MemorySecureStorage()
    let store = store(storage)
    var iterator = store.sessionFlow.makeAsyncIterator()
    let initial = try await iterator.next()
    #expect(initial != nil && initial.flatMap { $0 } == nil)
    try await store.save(session: Session())
    #expect(try await iterator.next() == Session())
    try await store.save(session: Session())
    try await store.clear()
    let cleared = try await iterator.next()
    #expect(cleared != nil && cleared.flatMap { $0 } == nil)
  }
  @Test func credentialKeysRequiredFieldsAndExtras() async throws {
    let storage = MemorySecureStorage()
    let session = AccessSession(backupBaseUrl: "backup", activeBaseUrl: "active")
    let store = KeychainCredentialStore<AccessSession>(storage: storage, account: "one", sourceName: "Test",
      sessionFrom: { fields, decrypt in
        guard decrypt("extra") == "custom" else { return nil }
        return AccessSession(displayName: fields.displayName, baseUrl: fields.baseUrl,
          backupBaseUrl: fields.backupBaseUrl, activeBaseUrl: fields.activeBaseUrl, username: fields.username,
          accessToken: fields.accessToken, refreshToken: fields.refreshToken)
      }, extraFields: { _ in ["extra": "custom"] })
    try await store.save(session: session)
    let bytes = try #require(storage.state.value.values["one"])
    let fields = try JSONDecoder().decode([String: String].self, from: bytes)
    #expect(fields == ["display_name": "Server", "base_url": "https://example.com", "backup_base_url": "backup",
                      "active_base_url": "active", "username": "reader", "access_token": "stale-access-token",
                      "refresh_token": "refresh-token", "extra": "custom"])
    #expect(credentialStore(storage, account: "one").sessionFlow.value == session)
    #expect(credentialStore(storage, account: "two").sessionFlow.value == nil)
    for key in ["display_name", "base_url", "username", "access_token"] {
      var missing = fields; missing[key] = nil
      storage.state.update { $0.values["one"] = try? JSONEncoder().encode(missing) }
      #expect(credentialStore(storage, account: "one").sessionFlow.value == nil)
    }
    storage.state.update { $0.failWrite = true; $0.failDelete = true }
    await #expect(throws: SessionPersistenceError.self) {
      try await credentialStore(storage).save(session: session)
    }
  }
  @Test(.enabled(if: ProcessInfo.processInfo.environment["YABAI_KEYCHAIN_TESTS"] == "1"))
  func realKeychainRoundTripIsolationAndAccessibility() throws {
    let service = "yabai.tests.\(UUID().uuidString)"
    let storage = KeychainSessionSecureStorage(service: service)
    defer { try? storage.delete(account: "one"); try? storage.delete(account: "two") }
    #expect(try storage.read(account: "one") == nil)
    try storage.write(account: "one", data: Data("first".utf8))
    try storage.write(account: "two", data: Data("other".utf8))
    try storage.write(account: "one", data: Data("updated".utf8))
    #expect(try storage.read(account: "one") == Data("updated".utf8))
    #expect(try storage.read(account: "two") == Data("other".utf8))
    let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service, kSecAttrAccount as String: "one", kSecReturnAttributes as String: true]
    var result: CFTypeRef?
    #expect(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)
    #if os(iOS)
    // The legacy macOS file keychain used by unsigned tests does not retain this attribute.
    #expect((result as? [String: Any])?[kSecAttrAccessible as String] as? String == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
    #endif
    try storage.delete(account: "one")
    try storage.delete(account: "one")
    #expect(try storage.read(account: "one") == nil)
  }
}

extension KeychainSourceSessionStoreTests {
  @Test func cancelledAfterWritePublishesCommittedSession() async throws {
    let storage = PausedWrite()
    let store = credentialStore(storage)
    let fresh = AccessSession(accessToken: "fresh", refreshToken: "rotated")
    let task = Task { try await store.save(session: fresh) }
    var written = storage.written.stream.makeAsyncIterator()
    _ = await written.next()
    task.cancel()
    storage.release.signal()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(credentialStore(storage).sessionFlow.value == fresh)
    #expect(store.sessionFlow.value == fresh)
  }
}

private final class PausedWrite: SessionSecureStorage {
  let memory = MemorySecureStorage()
  let written = AsyncStream<Void>.makeStream()
  let release = DispatchSemaphore(value: 0)
  func read(account: String) throws -> Data? { try memory.read(account: account) }
  func delete(account: String) throws { try memory.delete(account: account) }
  func write(account: String, data: Data) throws {
    try memory.write(account: account, data: data)
    written.continuation.yield(())
    release.wait()
  }
}
