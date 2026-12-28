import CoreModel
import DataRepository
import OSLog

private extension RemoteServerAddressPreference {
  func tryPrimaryAddresses() async throws {
    do {
      try await preferPrimaryAddresses()
    } catch {
      try Task.checkCancellation()
      if isCancellation(error) { throw CancellationError() }
      Logger(subsystem: "yabai", category: "Network").error("Couldn’t save primary server address")
    }
  }
}

public struct StoredSessionServerAddressPreference: RemoteServerAddressPreference {
  private let preferences: [SourceType: any RemoteServerAddressPreference]

  public init(preferences: [SourceType: any RemoteServerAddressPreference]) {
    self.preferences = preferences
  }

  public func preferPrimaryAddresses() async throws {
    for source in SourceType.allCases {
      try Task.checkCancellation()
      try await preferences[source]?.tryPrimaryAddresses()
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
    try await beginObservation().run(onNewConnection)
  }

  func beginObservation() -> NetworkConnectionObservation {
    NetworkConnectionObservation(monitor.networkStateFlow, preference)
  }
}

// Register the path monitor during start(). For a conflated flow remember the initial
// path even if a different value overwrites its replay before the first actor hop.
actor NetworkConnectionObservation {
  private let iterator: ModelFlow<AppNetworkState>.AsyncIterator
  private var previous: AppNetworkState?
  private let preference: any RemoteServerAddressPreference

  init(_ flow: ModelFlow<AppNetworkState>, _ preference: any RemoteServerAddressPreference) {
    previous = flow.currentValue?()
    iterator = flow.makeAsyncIterator()
    self.preference = preference
  }

  func run(_ onNewConnection: @Sendable () async throws -> Void) async throws {
    var events = iterator
    while let state = try await events.next(isolation: self) {
      try Task.checkCancellation()
      let isNew = state.isNewConnectionAfter(previous: previous)
      previous = state
      guard isNew else { continue }
      try await preference.tryPrimaryAddresses()
      try Task.checkCancellation()
      try await onNewConnection()
    }
    try Task.checkCancellation()
  }
}
