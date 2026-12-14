import CoreModel
import DataRepository
import Foundation
import Synchronization
import Testing

@testable import AppKavita

private final class MemoryStorage: SessionSecureStorage {
  let records = Mutex(ModelStringMap<Data>())
  func read(account: String) -> Data? { records.withLock { $0[account] } }
  func write(account: String, data: Data) { records.withLock { $0[account] = data } }
  func delete(account: String) { records.withLock { $0[account] = nil } }
}

struct KavitaCredentialStoreTest {
  private let account = "unified_reader_kavita_credentials"

  @Test("store saves and reloads the API key with the shared fields")
  func storeSavesAndReloadsTheAPIKeyWithTheSharedFields() async throws {
    let storage = MemoryStorage()
    let session = KavitaStoredSession(
      displayName: "Home Kavita", baseUrl: "https://kavita.example",
      backupBaseUrl: "https://backup.kavita.example",
      activeBaseUrl: "https://backup.kavita.example",
      username: "reader", accessToken: "access-token", refreshToken: nil, apiKey: "api-key")
    try await KeychainKavitaCredentialStore(storage: storage).save(session: session)
    let data = try #require(storage.read(account: account))
    let fields = try JSONDecoder().decode([String: String].self, from: data)
    #expect(fields["api_key"] == "api-key")
    #expect(fields["refresh_token"] == nil)
    let reloaded = KeychainKavitaCredentialStore(storage: storage)
    #expect(reloaded.sessionFlow.value == session)
    try await reloaded.clear()
    #expect(reloaded.sessionFlow.value == nil)
    #expect(storage.records.withLock { $0.isEmpty })
  }

  @Test("a saved sign-in without its access token reads as none")
  func aSavedSignInWithoutItsAccessTokenReadsAsNone() throws {
    let storage = MemoryStorage()
    let fields = [
      "display_name": "Home Kavita", "base_url": "https://kavita.example", "username": "reader",
    ]
    storage.write(account: account, data: try JSONEncoder().encode(fields))
    #expect(KeychainKavitaCredentialStore(storage: storage).sessionFlow.value == nil)
  }
}
