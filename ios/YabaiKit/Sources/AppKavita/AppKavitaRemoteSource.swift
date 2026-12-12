import AppCore
import CoreModel
import DataRepository
import FeatureSettings

public final class AppKavitaRemoteSource: TypedRemoteSource {
  public typealias Request = KavitaCatalogSyncRequest
  public typealias Session = KavitaStoredSession
  private let coordinator: AppKavitaCoordinator
  public let sourceType = SourceType.KAVITA
  public let typedSessionFlow: CurrentValueFlow<Session?>
  public let libraryRefreshAction = ServerConnectionAction.fastSync
  public let seriesToCloseOnSync: ModelOrderedSet<SourceType> = [.KAVITA]
  public let syncStartProgress = SourceSyncProgress(
    message: KavitaSyncSteps.connecting.message, fraction: KavitaSyncSteps.connecting.fraction)

  public init(
    kavitaCoordinator: AppKavitaCoordinator, kavitaCredentialStore: any KavitaCredentialStore
  ) {
    coordinator = kavitaCoordinator
    typedSessionFlow = kavitaCredentialStore.sessionFlow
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
    let report: @Sendable (KavitaSyncProgress) -> Void = {
      onProgress(SourceSyncProgress(message: $0.message, fraction: $0.fraction))
    }
    if action == .fastSync {
      return try await coordinator.executeFastSync(
        preparation: preparation, clearCoverState: clearCoverState, onProgress: report)
    }
    return try await coordinator.executeSync(
      preparation: preparation, clearCoverState: clearCoverState, onProgress: report)
  }

  public func syncingMessage(action: ServerConnectionAction) -> String {
    action == .fastSync ? "Fast syncing Kavita library." : "Syncing \(name) library."
  }

  public func missingSessionMessage(action: ServerConnectionAction) -> String {
    action == .fastSync
      ? "Connect to Kavita before fast syncing the library."
      : "Connect to \(name) before syncing the library."
  }
}
