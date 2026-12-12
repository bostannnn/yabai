import CoreModel
import DataRepository

public struct StoredSessionServerAddressPreference: RemoteServerAddressPreference {
  private let preferences: [SourceType: any RemoteServerAddressPreference]

  public init(preferences: [SourceType: any RemoteServerAddressPreference]) {
    self.preferences = preferences
  }

  public func preferPrimaryAddresses() async throws {
    for source in SourceType.allCases {
      try Task.checkCancellation()
      try await preferences[source]?.preferPrimaryAddresses()
    }
  }
}

public struct AppNetworkChangeCoordinator: Sendable {
  private let monitor: any AppNetworkConnectivityMonitor
  private let preference: any RemoteServerAddressPreference

  public init(
    networkConnectivityMonitor: any AppNetworkConnectivityMonitor,
    serverAddressPreference: any RemoteServerAddressPreference
  ) {
    monitor = networkConnectivityMonitor
    preference = serverAddressPreference
  }

  public func observeNewConnections(onNewConnection: @Sendable () async throws -> Void) async throws {
    var previous: AppNetworkState?
    for try await state in monitor.networkStateFlow {
      try Task.checkCancellation()
      let isNew = state.isNewConnectionAfter(previous: previous)
      previous = state
      guard isNew else { continue }
      try await preference.preferPrimaryAddresses()
      try Task.checkCancellation()
      try await onNewConnection()
    }
    try Task.checkCancellation()
  }
}
