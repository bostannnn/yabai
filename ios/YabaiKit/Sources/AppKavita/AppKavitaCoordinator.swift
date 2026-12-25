import AppCore
import CoreModel
import DataKavita
import DataRepository
import FeatureSettings
import Foundation

typealias KavitaSyncPreparation = SourceSyncPreparation<
  KavitaCatalogSyncRequest, KavitaStoredSession
>

public final class AppKavitaCoordinator: Sendable {
  private let syncer: any KavitaCatalogSyncer
  private let store: any KavitaCredentialStore
  private let policy: RemoteSourceConnectivityPolicy
  private let missingKey =
    "Re-enter the Kavita password once to refresh the API key for covers and reading."

  public init(
    kavitaCatalogSyncer: any KavitaCatalogSyncer, kavitaCredentialStore: any KavitaCredentialStore,
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    syncer = kavitaCatalogSyncer
    store = kavitaCredentialStore
    policy = remoteSourceConnectivityPolicy
  }

  private func matchingStoredSession(_ base: String, _ backup: String?, _ username: String)
    -> KavitaStoredSession?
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

  func prepareConnect(connection: RemoteSourceConnectionUiState) -> KavitaSyncPreparation {
    switch prepareRemoteConnectInput(
      connection: connection, displayName: connection.displayName, baseUrl: connection.baseUrl,
      backupBaseUrl: connection.backupBaseUrl, username: connection.username,
      password: connection.password,
      invalidConnection: { invalid(connection, $0) }, matchingStoredSession: matchingStoredSession,
      missingRequiredFieldsMessage: "Fill in the Kavita server name and username.",
      missingCredentialMessage: "Enter the Kavita password or use the saved server details.",
      validateSavedSession: { session, password in
        password == nil && nonblank(session?.apiKey) == nil ? missingKey : nil
      })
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
          accessToken: saved?.accessToken, refreshToken: saved?.refreshToken, apiKey: saved?.apiKey),
        activeConnection: active,
        fallbackSession: saved?.copy {
          $0.displayName = input.displayName
          $0.baseUrl = input.baseUrl
          $0.backupBaseUrl = input.backupBaseUrl
          $0.activeBaseUrl = input.activeBaseUrl
          $0.username = input.username
        },
        successConnectionMessage: connectionSuccessMessage(
          message: "Connected to Kavita. Tap Sync now to get your library.",
          cleartextWarningMessage: input.cleartextWarningMessage),
        failurePrefix: "Unable to connect to Kavita")
    }
  }

  func prepareRefresh(connection: RemoteSourceConnectionUiState) -> KavitaSyncPreparation {
    switch prepareRemoteRefreshInput(
      connection: connection, storedSession: store.sessionFlow.value,
      restoreConnection: { $0.withStoredSession(session: $1) },
      refreshedConnectionState: refreshedConnectionState, invalidConnection: invalid,
      validateStoredSession: { nonblank($0.apiKey) == nil ? missingKey : nil })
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
          refreshToken: saved.refreshToken, apiKey: saved.apiKey),
        activeConnection: active, fallbackSession: saved,
        successConnectionMessage: connectionSuccessMessage(
          message: "Kavita library synced.", cleartextWarningMessage: warning),
        failurePrefix: "Unable to sync Kavita")
    }
  }

  func executeConnect(preparation: KavitaSyncReady) async throws -> SourceConnectExecutionResult {
    let outcome = try await runSuspendCatching {
      let result = try await syncer.connect(
        request: preparation.request,
        onSessionRenewed: store.renewedTokensSaver(preparation: preparation))
      try Task.checkCancellation()
      try await store.saveAfterRun(
        preparation: preparation, session: result.session, activeBaseUrl: result.activeBaseUrl)
      policy.markReachable(.KAVITA)
      return result
    }
    switch outcome {
    case .success(let result):
      return .success(
        libraryCount: result.libraryCount, availableLibraries: result.libraries,
        connection: preparation.completed(message: preparation.successConnectionMessage))
    case .failure(let error):
      let (message, state) = try failure(preparation, error)
      return .failure(message: message, connection: state)
    }
  }

  func executeSync(
    preparation: KavitaSyncReady, clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (KavitaSyncProgress) -> Void = { _ in }
  ) async throws -> SourceSyncExecutionResult {
    try await run(
      preparation, fast: false, clearCoverState: clearCoverState, onProgress: onProgress)
  }

  func executeFastSync(
    preparation: KavitaSyncReady, clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (KavitaSyncProgress) -> Void = { _ in }
  ) async throws -> SourceSyncExecutionResult {
    try await run(preparation, fast: true, clearCoverState: clearCoverState, onProgress: onProgress)
  }

  private func run(
    _ preparation: KavitaSyncReady, fast: Bool, clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (KavitaSyncProgress) -> Void
  ) async throws -> SourceSyncExecutionResult {
    let outcome = try await runSuspendCatching {
      let save = store.renewedTokensSaver(preparation: preparation)
      let result =
        try await fast
        ? syncer.fastSync(
          request: preparation.request, onProgress: onProgress, onSessionRenewed: save)
        : syncer.sync(request: preparation.request, onProgress: onProgress, onSessionRenewed: save)
      try await store.saveAfterRun(
        preparation: preparation, session: result.session, activeBaseUrl: result.activeBaseUrl)
      policy.markReachable(.KAVITA)
      if !fast || result.hasCatalogChanges { try await clearCoverState() }
      return result
    }
    switch outcome {
    case .success(let result):
      var message = preparation.successConnectionMessage
      if fast, let range = message.range(of: "Kavita library synced.", options: .literal) {
        message.replaceSubrange(range, with: "Kavita fast sync complete.")
      }
      let warning = progressPushWarningMessage(
        sourceLabel: "Kavita", failures: result.progressPushFailures)
      if let warning { message += " " + warning }
      return .success(
        libraryCount: result.libraryCount, itemCount: result.itemCount,
        supportedFormatCounts: result.supportedFormatCounts, availableLibraries: result.libraries,
        hasCatalogChanges: !fast || result.hasCatalogChanges,
        connection: preparation.completed(message: message, isError: warning != nil))
    case .failure(let error):
      let (message, state) = try failure(preparation, error)
      return .failure(message: message, connection: state)
    }
  }

  private func failure(_ preparation: KavitaSyncReady, _ error: any Error) throws
    -> (String, RemoteSourceConnectionUiState)
  {
    try Task.checkCancellation()
    policy.markFromFailure(.KAVITA, throwable: error)
    let message = "\(preparation.failurePrefix): \(error.userFacingMessage())"
    var state = preparation.completed(message: message, isError: true, failed: true)
    state.unreachable = error.serverUnreachable
    return (message, state)
  }
}

extension SourceSyncPreparation.Ready
where Request == KavitaCatalogSyncRequest, Session == KavitaStoredSession {
  fileprivate func completed(message: String, isError: Bool = false, failed: Bool = false)
    -> RemoteSourceConnectionUiState
  {
    var state = activeConnection
    if !failed {
      state.password = ""
      state.hasStoredSession = true
    }
    state.isConnecting = false
    state.syncProgressFraction = nil
    state.syncProgressLabel = nil
    state.message = message
    state.isError = isError
    return state
  }
}
