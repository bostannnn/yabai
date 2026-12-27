import CoreModel
import DataGrimmory
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import AppGrimmory

private final class MemoryStorage: SessionSecureStorage {
  let records = Mutex(ModelStringMap<Data>())
  let unreadable = Mutex(false)
  func read(account: String) throws -> Data? {
    if unreadable.withLock({ $0 }) { throw CocoaError(.fileReadNoPermission) }
    return records.withLock { $0[account] }
  }
  func write(account: String, data: Data) { records.withLock { $0[account] = data } }
  func delete(account: String) { records.withLock { $0[account] = nil } }
}

struct GrimmoryCredentialStoreTest {
  private struct CancelOnRefresh: StubGrimmoryApi {
    func refreshSession(refreshToken: String) async throws -> GrimmorySession {
      let pair = GrimmorySession(accessToken: "renewed", refreshToken: "rotated")
      withUnsafeCurrentTask { $0?.cancel() }
      return pair
    }
  }

  @Test func catalogRotationSurvivesCancellationAtRefreshResponse() async throws {
    let storage = MemoryStorage()
    let store = KeychainGrimmoryCredentialStore(storage: storage)
    try await store.save(session: session)
    let run = GrimmoryCatalogSession(store: store, initial: session)
    let sync = Task {
      try await GrimmoryCatalogSession.$current.withValue(run) {
        try await CancelOnRefresh().catalogRenewal.refreshSession(session.requiredRefreshToken)
      }
    }
    await #expect(throws: CancellationError.self) { try await sync.value }
    let expected = session.withTokens(.init(accessToken: "renewed", refreshToken: "rotated"))
    #expect(store.sessionFlow.value == expected)
    #expect(KeychainGrimmoryCredentialStore(storage: storage).sessionFlow.value == expected)
  }

  private let account = "unified_reader_grimmory_credentials"
  private let session = GrimmoryStoredSession(
    displayName: "Home Grimmory", baseUrl: "https://grimmory.example",
    username: "reader", accessToken: "access-token", refreshToken: "refresh-token")

  @Test("store saves reloads and clears grimmory session")
  func storeSavesReloadsAndClearsGrimmorySession() async throws {
    let storage = MemoryStorage()
    let store = KeychainGrimmoryCredentialStore(storage: storage)
    try await store.save(session: session)
    #expect(store.sessionFlow.value == session)
    #expect(try storage.read(account: account) != nil)
    let reloaded = KeychainGrimmoryCredentialStore(storage: storage)
    #expect(reloaded.sessionFlow.value == session)
    try await reloaded.clear()
    #expect(reloaded.sessionFlow.value == nil)
    #expect(storage.records.withLock { $0.isEmpty })
  }

  @Test("store keeps stored session when credential decrypt fails")
  func storeKeepsStoredSessionWhenCredentialDecryptFails() async throws {
    let storage = MemoryStorage()
    try await KeychainGrimmoryCredentialStore(storage: storage).save(session: session)
    storage.unreadable.withLock { $0 = true }
    #expect(KeychainGrimmoryCredentialStore(storage: storage).sessionFlow.value == nil)
    #expect(storage.records.withLock { !$0.isEmpty })
    storage.unreadable.withLock { $0 = false }
    #expect(
      KeychainGrimmoryCredentialStore(storage: storage).sessionFlow.value?.accessToken
        == "access-token")
  }

  @Test func addedMissingRefreshTokenIsIncomplete() throws {
    let storage = MemoryStorage()
    let fields = [
      "display_name": session.displayName, "base_url": session.baseUrl,
      "username": session.username, "access_token": session.accessToken,
    ]
    storage.write(account: account, data: try JSONEncoder().encode(fields))
    #expect(KeychainGrimmoryCredentialStore(storage: storage).sessionFlow.value == nil)
  }

  @Test func addedSessionAndRequestUseLiteralUTF16Identity() {
    let first = session.copy { $0.username = "caf\u{E9}" }
    let other = session.copy { $0.username = "cafe\u{301}" }
    #expect(Set([first, other]).count == 2)
    let request = GrimmoryCatalogSyncRequest(
      displayName: "Home", baseUrl: session.baseUrl, username: first.username)
    #expect(request != request.copy { $0.username = other.username })
  }
}
