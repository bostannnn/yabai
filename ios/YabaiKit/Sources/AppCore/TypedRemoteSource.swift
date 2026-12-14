import CoreModel
import DataRepository
import FeatureSettings

/// Swift's associated types preserve Kotlin's abstract class request/session pairing.
public protocol TypedRemoteSource: RemoteSource {
  associatedtype Request: SourceSyncRequest
  associatedtype Session: StoredSourceSession
  var typedSessionFlow: CurrentValueFlow<Session?> { get }
  func prepareConnectRequest(connection: RemoteSourceConnectionUiState) -> SourceSyncPreparation<
    Request, Session
  >
  func prepareRefreshRequest(connection: RemoteSourceConnectionUiState) -> SourceSyncPreparation<
    Request, Session
  >
  func executeConnectRequest(preparation: SourceSyncPreparation<Request, Session>.Ready)
    async throws -> SourceConnectExecutionResult
  func executeSyncRequest(
    preparation: SourceSyncPreparation<Request, Session>.Ready, action: ServerConnectionAction,
    clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (SourceSyncProgress) -> Void
  ) async throws -> SourceSyncExecutionResult
}

extension TypedRemoteSource {
  public var sessionFlow: RemoteSourceSessionFlow { RemoteSourceSessionFlow(typedSessionFlow) }
  public func prepareConnect(connection: RemoteSourceConnectionUiState) -> RemoteSourcePreparation {
    bindExecution(prepareConnectRequest(connection: connection))
  }
  public func prepareRefresh(connection: RemoteSourceConnectionUiState) -> RemoteSourcePreparation {
    bindExecution(prepareRefreshRequest(connection: connection))
  }
  private func bindExecution(_ preparation: SourceSyncPreparation<Request, Session>)
    -> RemoteSourcePreparation
  {
    switch preparation {
    case .invalid(let connection): return .invalid(connection: connection)
    case .missingSession: return .missingSession
    case .ready(let request, let connection, let session, let success, let failure):
      let ready = SourceSyncPreparation<Request, Session>.Ready(
        request: request, activeConnection: connection, fallbackSession: session,
        successConnectionMessage: success, failurePrefix: failure)
      return .ready(
        RemoteSourcePreparation.Ready(
          request: request, activeConnection: connection,
          executeConnect: { try await self.executeConnectRequest(preparation: ready) },
          executeSync: { action, clear, progress in
            try await self.executeSyncRequest(
              preparation: ready, action: action,
              clearCoverState: clear, onProgress: progress)
          }))
    }
  }
}

extension SourceSyncPreparation where Request: SourceSyncRequest {
  public struct Ready: Sendable {
    public let request: Request
    public let activeConnection: RemoteSourceConnectionUiState
    public let fallbackSession: Session?
    public let successConnectionMessage: String
    public let failurePrefix: String
    public init(
      request: Request, activeConnection: RemoteSourceConnectionUiState,
      fallbackSession: Session?, successConnectionMessage: String, failurePrefix: String
    ) {
      self.request = request
      self.activeConnection = activeConnection
      self.fallbackSession = fallbackSession
      self.successConnectionMessage = successConnectionMessage
      self.failurePrefix = failurePrefix
    }
  }
}
