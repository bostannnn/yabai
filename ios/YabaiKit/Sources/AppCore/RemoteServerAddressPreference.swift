import DataRepository

public protocol RemoteServerAddressPreference: Sendable {
  func preferPrimaryAddresses() async throws
}
public final class SourceSessionServerAddressPreference<Session: StoredSourceSession>:
  RemoteServerAddressPreference
{
  private let store: any SourceSessionStore<Session>
  private let clear: @Sendable (Session) -> Session
  public init(
    store: any SourceSessionStore<Session>, clear: @escaping @Sendable (Session) -> Session
  ) {
    self.store = store
    self.clear = clear
  }
  public func preferPrimaryAddresses() async throws {
    guard let session = store.sessionFlow.value else { return }
    try await store.update(for: session) { [clear] current in
      current.activeBaseUrl == nil ? nil : clear(current)
    }
  }
}
