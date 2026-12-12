import CoreModel
import DataRepository

public struct KeychainKavitaCredentialStore: KavitaCredentialStore {
  private let store: KeychainCredentialStore<KavitaStoredSession>

  public init(storage: any SessionSecureStorage) {
    store = KeychainCredentialStore(
      storage: storage, account: "unified_reader_kavita_credentials", sourceName: "Kavita",
      sessionFrom: { fields, read in
        KavitaStoredSession(
          displayName: fields.displayName, baseUrl: fields.baseUrl,
          backupBaseUrl: fields.backupBaseUrl, activeBaseUrl: fields.activeBaseUrl,
          username: fields.username, accessToken: fields.accessToken,
          refreshToken: fields.refreshToken, apiKey: read("api_key"))
      },
      extraFields: { ["api_key": $0.apiKey] })
  }

  public var sessionFlow: CurrentValueFlow<KavitaStoredSession?> { store.sessionFlow }
  public func save(session: KavitaStoredSession) async throws {
    try await store.save(session: session)
  }
  public func clear() async throws { try await store.clear() }
}
