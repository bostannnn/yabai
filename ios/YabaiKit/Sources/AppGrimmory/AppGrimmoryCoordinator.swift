import AppCore
import CoreModel
import DataGrimmory
import DataRepository
import FeatureSettings
import Foundation

extension GrimmoryStoredSession: MutableActiveAddress {}

typealias GrimmorySyncPreparation = SourceSyncPreparation<
  GrimmoryCatalogSyncRequest, GrimmoryStoredSession
>

public final class AppGrimmoryCoordinator: Sendable {
  private let syncer: any GrimmoryCatalogSyncer
  private let store: any GrimmoryCredentialStore
  private let policy: RemoteSourceConnectivityPolicy
  public init(
    grimmoryCatalogSyncer: any GrimmoryCatalogSyncer,
    grimmoryCredentialStore: any GrimmoryCredentialStore,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    syncer = grimmoryCatalogSyncer
    store = grimmoryCredentialStore
    policy = remoteSourceConnectivityPolicy
  }

  private func matchingStoredSession(_ base: String, _ backup: String?, _ username: String)
    -> GrimmoryStoredSession?
  {
    guard let session = store.sessionFlow.value,
      session.matchesServerIdentity(baseUrl: base, backupBaseUrl: backup, username: username)
    else { return nil }
    return session
  }

  public func refreshedConnectionState(connection: RemoteSourceConnectionUiState)
    -> RemoteSourceConnectionUiState
  {
    refreshedRemoteConnectionState(
      connection: connection, baseUrl: connection.baseUrl, backupBaseUrl: connection.backupBaseUrl,
      username: connection.username,
      copyHasStoredSession: { current, stored in
        var updated = current
        updated.hasStoredSession = stored
        return updated
      }, matchingStoredSession: matchingStoredSession)
  }

  private func invalid(_ connection: RemoteSourceConnectionUiState, _ message: String)
    -> RemoteSourceConnectionUiState
  {
    var updated = connection
    updated.message = message
    updated.isError = true
    return updated
  }

  func prepareConnect(connection: RemoteSourceConnectionUiState) -> GrimmorySyncPreparation {
    switch prepareRemoteConnectInput(
      connection: connection, displayName: connection.displayName, baseUrl: connection.baseUrl,
      backupBaseUrl: connection.backupBaseUrl, username: connection.username,
      password: connection.password,
      invalidConnection: { invalid(connection, $0) }, matchingStoredSession: matchingStoredSession,
      missingRequiredFieldsMessage: "Fill in the Grimmory server name and username.",
      missingCredentialMessage: "Enter the Grimmory password or use the saved server details.")
    {
    case .invalid(let state): return .invalid(connection: state)
    case .ready(let input):
      var active = connection
      active.baseUrl = input.baseUrl
      active.backupBaseUrl = input.backupBaseUrl ?? ""
      let saved = input.savedSession
      return .ready(
        request: .init(
          displayName: input.displayName, baseUrl: input.baseUrl,
          backupBaseUrl: input.backupBaseUrl,
          activeBaseUrl: input.activeBaseUrl, username: input.username, password: input.password,
          accessToken: saved?.accessToken, refreshToken: saved?.refreshToken),
        activeConnection: active,
        fallbackSession: saved?.copy {
          $0.displayName = input.displayName
          $0.baseUrl = input.baseUrl
          $0.backupBaseUrl = input.backupBaseUrl
          $0.activeBaseUrl = input.activeBaseUrl
          $0.username = input.username
        },
        successConnectionMessage: connectionSuccessMessage(
          message: "Connected to Grimmory. Tap Sync now to get your library.",
          cleartextWarningMessage: input.cleartextWarningMessage),
        failurePrefix: "Unable to connect to Grimmory")
    }
  }

  func prepareRefresh(connection: RemoteSourceConnectionUiState) -> GrimmorySyncPreparation {
    switch prepareRemoteRefreshInput(
      connection: connection, storedSession: store.sessionFlow.value,
      restoreConnection: { $0.withStoredSession(session: $1) },
      refreshedConnectionState: refreshedConnectionState, invalidConnection: invalid)
    {
    case .missingSession: return .missingSession
    case .invalid(let state): return .invalid(connection: state)
    case .ready(let active, let saved, let warning):
      return .ready(
        request: .init(
          displayName: saved.displayName, baseUrl: saved.baseUrl,
          backupBaseUrl: saved.backupBaseUrl,
          activeBaseUrl: saved.activeBaseUrl, username: saved.username,
          accessToken: saved.accessToken,
          refreshToken: saved.refreshToken),
        activeConnection: active, fallbackSession: saved,
        successConnectionMessage: connectionSuccessMessage(
          message: "Grimmory library synced.", cleartextWarningMessage: warning),
        failurePrefix: "Unable to sync Grimmory")
    }
  }

  func executeConnect(preparation: GrimmorySyncReady) async throws -> SourceConnectExecutionResult {
    let outcome = try await runSuspendCatching {
      let result = try await syncer.connect(
        request: preparation.request)
      try Task.checkCancellation()
      try await store.saveAfterRun(
        preparation: preparation, session: result.session, activeBaseUrl: result.activeBaseUrl)
      policy.markReachable(.GRIMMORY)
      return result
    }
    switch outcome {
    case .success(let result):
      return .success(
        libraryCount: result.libraryCount,
        connection: preparation.completed(
          message: preparation.successConnectionMessage, syncing: false))
    case .failure(let error):
      let (message, state) = try failure(preparation, error, syncing: false)
      return .failure(message: message, connection: state)
    }
  }

  func executeSync(
    preparation: GrimmorySyncReady, clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (GrimmorySyncProgress) -> Void = { _ in }, refresh: Bool = false
  ) async throws -> SourceSyncExecutionResult {
    let outcome = try await runSuspendCatching {
      let request = preparation.request
      let stored = preparation.fallbackSession.map { GrimmoryCatalogSession(store: store, initial: $0) }
      let result = try await GrimmoryCatalogSession.$current.withValue(stored) {
        try await refresh
          ? syncer.refresh(request: request, onProgress: onProgress)
          : syncer.sync(request: request, onProgress: onProgress)
      }
      if let stored {
        // Renewals have already been saved. A later request may have renewed again.
        let expected = store.afterRenewal(stored.initial)
        try await store.commit(expected.copy {
          $0.displayName = request.displayName
          $0.baseUrl = request.baseUrl
          $0.backupBaseUrl = request.backupBaseUrl
          if expected.activeBaseUrl.map(textKey) == stored.initial.activeBaseUrl.map(textKey) {
            $0.activeBaseUrl = result.activeBaseUrl ?? request.activeBaseUrl
          }
          $0.username = request.username
        }, replacing: expected)
      } else {
        try await store.saveAfterRun(
          preparation: preparation, session: result.session, activeBaseUrl: result.activeBaseUrl)
      }
      policy.markReachable(.GRIMMORY)
      try await clearCoverState()
      return result
    }
    switch outcome {
    case .success(let result):
      var message = preparation.successConnectionMessage
      let warning = progressPushWarningMessage(
        sourceLabel: "Grimmory", failures: result.progressPushFailures)
      if let warning { message += " " + warning }
      return .success(
        libraryCount: result.libraryCount, itemCount: result.itemCount,
        supportedFormatCounts: result.supportedFormatCounts,
        connection: preparation.completed(message: message, isError: warning != nil))
    case .failure(let error):
      let (message, state) = try failure(preparation, error)
      return .failure(message: message, connection: state)
    }
  }

  private func failure(_ preparation: GrimmorySyncReady, _ error: any Error, syncing: Bool = true)
    throws
    -> (String, RemoteSourceConnectionUiState)
  {
    try Task.checkCancellation()
    policy.markFromFailure(.GRIMMORY, throwable: error)
    let message = "\(preparation.failurePrefix): \(error.userFacingMessage())"
    var state = preparation.completed(message: message, isError: true, failed: true, syncing: syncing)
    state.unreachable = error.serverUnreachable
    return (message, state)
  }
}

extension SourceSyncPreparation.Ready
where Request == GrimmoryCatalogSyncRequest, Session == GrimmoryStoredSession {
  fileprivate func completed(
    message: String, isError: Bool = false, failed: Bool = false, syncing: Bool = true
  )
    -> RemoteSourceConnectionUiState
  {
    var state = activeConnection
    if !failed {
      state.password = ""
      state.hasStoredSession = true
    }
    state.isConnecting = false
    if syncing {
      state.syncProgressFraction = nil
      state.syncProgressLabel = nil
    }
    state.message = message
    state.isError = isError
    return state
  }
}

typealias GrimmorySyncReady = SourceSyncPreparation<
  GrimmoryCatalogSyncRequest, GrimmoryStoredSession
>
  .Ready

extension GrimmoryCredentialStore {
  func saveAfterRun(
    preparation: GrimmorySyncReady, session: GrimmorySession?, activeBaseUrl: String?
  )
    async throws
  {
    let request = preparation.request
    try await persistRemoteSession(
      sessionStore: self, session: session,
      fallbackSession: preparation.fallbackSession, displayName: request.displayName,
      baseUrl: request.baseUrl, backupBaseUrl: request.backupBaseUrl,
      activeBaseUrl: activeBaseUrl ?? request.activeBaseUrl, username: request.username,
      toStoredSession: { session, name, url, backup, active, username in
        session.toStoredSession(
          displayName: name, baseUrl: url, backupBaseUrl: backup, activeBaseUrl: active,
          username: username)
      },
      restoreFallbackSession: { saved, name, url, backup, active, username in
        saved.copy {
          $0.displayName = name
          $0.baseUrl = url
          $0.backupBaseUrl = backup
          $0.activeBaseUrl = active
          $0.username = username
        }
      })
  }
}
