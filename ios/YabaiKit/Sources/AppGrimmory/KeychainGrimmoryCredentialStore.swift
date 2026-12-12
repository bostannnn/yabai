import CoreModel
import DataRepository

public struct KeychainGrimmoryCredentialStore: GrimmoryCredentialStore {
  private let store: KeychainCredentialStore<GrimmoryStoredSession>

  public init(storage: any SessionSecureStorage) {
    store = KeychainCredentialStore(
      storage: storage, account: "unified_reader_grimmory_credentials", sourceName: "Grimmory",
      sessionFrom: { fields, _ in
        guard let refresh = fields.refreshToken else { return nil }
        return GrimmoryStoredSession(
          displayName: fields.displayName, baseUrl: fields.baseUrl,
          backupBaseUrl: fields.backupBaseUrl, activeBaseUrl: fields.activeBaseUrl,
          username: fields.username, accessToken: fields.accessToken,
          refreshToken: refresh)
      })
  }

  public var sessionFlow: CurrentValueFlow<GrimmoryStoredSession?> { store.sessionFlow }
  public func save(session: GrimmoryStoredSession) async throws {
    try await store.save(session: session)
  }
  public func clear() async throws { try await store.clear() }
}
