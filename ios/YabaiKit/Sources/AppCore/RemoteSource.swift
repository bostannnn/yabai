import CoreModel
import DataRepository
import FeatureSettings

/// Connection and sync policy owned by a source. The session remains typed across the flow.
public protocol RemoteSource: Sendable {
  var sourceType: SourceType { get }
  var capabilities: ModelOrderedSet<SourceCapability> { get }
  var sessionFlow: RemoteSourceSessionFlow { get }
  var syncStartProgress: SourceSyncProgress { get }
  var name: String { get }
  var libraryRefreshAction: ServerConnectionAction { get }
  var seriesToCloseOnSync: ModelOrderedSet<SourceType> { get }
  func prepareConnect(connection: RemoteSourceConnectionUiState) -> RemoteSourcePreparation
  func prepareRefresh(connection: RemoteSourceConnectionUiState) -> RemoteSourcePreparation
  func refreshedConnectionState(connection: RemoteSourceConnectionUiState)
    -> RemoteSourceConnectionUiState
  func executeConnect(preparation: RemoteSourcePreparation.Ready) async throws
    -> SourceConnectExecutionResult
  func executeSync(
    preparation: RemoteSourcePreparation.Ready, action: ServerConnectionAction,
    clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (SourceSyncProgress) -> Void
  ) async throws -> SourceSyncExecutionResult
  func progressAfter(current: Float?, reported: Float?) -> Float?
  func syncingMessage(action: ServerConnectionAction) -> String
  func missingSessionMessage(action: ServerConnectionAction) -> String
}

extension RemoteSource {
  public var capabilities: ModelOrderedSet<SourceCapability> { sourceType.profile.capabilities }
  public var name: String { RemoteSourceConnectionUiState(source: sourceType).displayName }
  public var libraryRefreshAction: ServerConnectionAction { .sync }
  public var seriesToCloseOnSync: ModelOrderedSet<SourceType> { [] }
  public func executeConnect(preparation: RemoteSourcePreparation.Ready) async throws
    -> SourceConnectExecutionResult
  {
    try await preparation.executeConnect()
  }
  public func executeSync(
    preparation: RemoteSourcePreparation.Ready, action: ServerConnectionAction,
    clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (SourceSyncProgress) -> Void
  ) async throws -> SourceSyncExecutionResult {
    try await preparation.executeSync(
      action: action, clearCoverState: clearCoverState, onProgress: onProgress)
  }
  public func progressAfter(current: Float?, reported: Float?) -> Float? {
    syncProgressFillAfter(current: current, reported: reported)
  }
  public func syncingMessage(action: ServerConnectionAction) -> String {
    "Syncing \(name) library."
  }
  public func missingSessionMessage(action: ServerConnectionAction) -> String {
    "Connect to \(name) before syncing the library."
  }
}
