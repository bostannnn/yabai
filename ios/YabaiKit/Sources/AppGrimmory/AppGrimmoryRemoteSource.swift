import AppCore
import CoreModel
import DataRepository
import FeatureSettings

public final class AppGrimmoryRemoteSource: TypedRemoteSource {
  public typealias Request = GrimmoryCatalogSyncRequest
  public typealias Session = GrimmoryStoredSession
  private let coordinator: AppGrimmoryCoordinator
  public let sourceType = SourceType.GRIMMORY
  public let typedSessionFlow: CurrentValueFlow<Session?>
  public let libraryRefreshAction = ServerConnectionAction.fastSync
  public let syncStartProgress = SourceSyncProgress(
    message: GrimmorySyncSteps.connecting.message, fraction: GrimmorySyncSteps.connecting.fraction)

  public init(
    grimmoryCoordinator: AppGrimmoryCoordinator,
    grimmoryCredentialStore: any GrimmoryCredentialStore
  ) {
    coordinator = grimmoryCoordinator
    typedSessionFlow = grimmoryCredentialStore.sessionFlow
  }

  public func prepareConnectRequest(connection: RemoteSourceConnectionUiState)
    -> SourceSyncPreparation<Request, Session>
  { coordinator.prepareConnect(connection: connection) }

  public func prepareRefreshRequest(connection: RemoteSourceConnectionUiState)
    -> SourceSyncPreparation<Request, Session>
  { coordinator.prepareRefresh(connection: connection) }

  public func refreshedConnectionState(connection: RemoteSourceConnectionUiState)
    -> RemoteSourceConnectionUiState
  { coordinator.refreshedConnectionState(connection: connection) }

  public func executeConnectRequest(preparation: SourceSyncPreparation<Request, Session>.Ready)
    async throws -> SourceConnectExecutionResult
  { try await coordinator.executeConnect(preparation: preparation) }

  public func executeSyncRequest(
    preparation: SourceSyncPreparation<Request, Session>.Ready, action: ServerConnectionAction,
    clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (SourceSyncProgress) -> Void
  ) async throws -> SourceSyncExecutionResult {
    let report: @Sendable (GrimmorySyncProgress) -> Void = {
      onProgress(SourceSyncProgress(message: $0.message, fraction: $0.fraction))
    }
    return try await coordinator.executeSync(
      preparation: preparation, clearCoverState: clearCoverState, onProgress: report,
      refresh: action == .fastSync)
  }
}
