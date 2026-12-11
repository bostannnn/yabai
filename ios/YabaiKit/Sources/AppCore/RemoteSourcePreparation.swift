import FeatureSettings

public enum RemoteSourcePreparation: Sendable {
  case invalid(connection: RemoteSourceConnectionUiState)
  case missingSession
  case ready(Ready)

  /// An operation retains its request and the source execution that prepared it.
  public struct Ready: Sendable {
    public let request: any SourceSyncRequest
    public let activeConnection: RemoteSourceConnectionUiState
    private let connect: @Sendable () async throws -> SourceConnectExecutionResult
    private let sync:
      @Sendable (
        ServerConnectionAction, @Sendable () async throws -> Void,
        @Sendable (SourceSyncProgress) -> Void
      ) async throws -> SourceSyncExecutionResult

    public init(
      request: any SourceSyncRequest, activeConnection: RemoteSourceConnectionUiState,
      executeConnect: @escaping @Sendable () async throws -> SourceConnectExecutionResult,
      executeSync:
        @escaping @Sendable (
          ServerConnectionAction, @Sendable () async throws -> Void,
          @Sendable (SourceSyncProgress) -> Void
        ) async throws -> SourceSyncExecutionResult
    ) {
      self.request = request
      self.activeConnection = activeConnection
      connect = executeConnect
      sync = executeSync
    }
    public func executeConnect() async throws -> SourceConnectExecutionResult {
      try await connect()
    }
    public func executeSync(
      action: ServerConnectionAction, clearCoverState: @Sendable () async throws -> Void,
      onProgress: @Sendable (SourceSyncProgress) -> Void
    ) async throws -> SourceSyncExecutionResult {
      try await sync(action, clearCoverState, onProgress)
    }
  }
}
