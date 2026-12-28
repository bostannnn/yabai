import CoreCommon
import CoreModel
import DataRepository
import FeatureSettings
import Foundation
import OSLog
import Synchronization

/// All connection and sync policy comes from the source. Only the asynchronous work is launched.
@MainActor public final class RemoteSourceConnectionController {
  public let form: RemoteSourceConnectionForm
  let remoteSource: any RemoteSource
  let source: SourceType
  let sessionFlow: RemoteSourceSessionFlow
  let libraryLists: RemoteSourceLibraryLists?
  private let covers: RemoteCoverController
  private let syncTimes: SourceSyncTimeStore

  public init(
    remoteSource: any RemoteSource, remoteCoverController: RemoteCoverController,
    sourceSyncTimes: SourceSyncTimeStore, libraryLists: RemoteSourceLibraryLists
  ) {
    self.remoteSource = remoteSource
    source = remoteSource.sourceType
    sessionFlow = remoteSource.sessionFlow
    form = RemoteSourceConnectionForm(remoteSource: remoteSource)
    self.libraryLists = remoteSource.capabilities.contains(.LIBRARY_LIST) ? libraryLists : nil
    covers = remoteCoverController
    syncTimes = sourceSyncTimes
  }

  public func initialize(updateState: AppUiStateUpdater) {
    form.update(updateState) { $0 = $0.withStoredSession(session: self.sessionFlow.value) }
  }

  private var signIn: Task<Void, Error>?

  /// The saved server's libraries, so a form put back to its saved values gets its reading defaults back too.
  private var savedLibraries: [Library] = []

  func rememberSavedLibraries(_ libraries: [Library]) { savedLibraries = libraries }

  /// Ends a sign-in and puts the saved server back into the form; with no sign-in running it only drops what was
  /// typed. A committed session survives cancellation. Refresh and background sync have their own lifetime.
  public func cancelConnect(updateState: AppUiStateUpdater) {
    signIn?.cancel()
    signIn = nil
    form.update(updateState) { current in
      let signingIn = current.activeAction == .connect
      guard let stored = self.sessionFlow.value else {
        if signingIn { current.end() }
        return
      }
      if !signingIn && current.isConnecting { return }
      let ends = signingIn || !current.hasStoredSession
      current.restore(stored, libraries: self.savedLibraries)
      if ends { current.end() }
    }
  }

  @discardableResult public func connect(
    stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater, scope: TaskScope,
    completion: @escaping SignInCompletion = { _ in }
  ) -> Task<Void, Error>? {
    let connection = form.connection(stateProvider())
    guard !connection.isConnecting else { completion(false); return nil }
    switch remoteSource.prepareConnect(connection: connection) {
    case .invalid(let invalid):
      finishConnection(invalid, updateState)
    case .missingSession: break
    case .ready(let ready):
      form.update(updateState) {
        $0 = ready.activeConnection
        $0.catalogRefreshFailed = false
        $0.isConnecting = true
        $0.activeAction = .connect
        $0.syncProgressFraction = nil
        $0.syncProgressLabel = nil
        $0.message = "Connecting to \(self.remoteSource.name)."
        $0.isError = false
      }
      signIn = launch(scope) { [self] in
        let success = try await finishConnect(ready, updateState)
        completion(success)
      }
      return signIn
    }
    completion(false)
    return nil
  }

  @discardableResult private func launch(
    _ scope: TaskScope, _ work: @escaping @MainActor @Sendable () async throws -> Void
  ) -> Task<Void, Error> {
    scope.launch {
      do {
        try await work()
      } catch {
        try Task.checkCancellation()
        if isCancellation(error) { throw CancellationError() }
        throw error
      }
    }
  }

  private func finishConnect(
    _ ready: RemoteSourcePreparation.Ready, _ updateState: AppUiStateUpdater
  ) async throws -> Bool {
    try Task.checkCancellation()
    let result = try await remoteSource.executeConnect(preparation: ready)
    try Task.checkCancellation()
    switch result {
    case .success(_, let libraries, var connection):
      try await rememberLibraries(ready.request, libraries, clearPages: true)
      try Task.checkCancellation()
      connection.availableLibraries = libraries
      finishConnection(connection, updateState)
      return connection.hasStoredSession && !connection.isError
    case .failure(_, let connection):
      finishConnection(connection, updateState)
      return false
    }
  }

  public func refresh(
    stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope, inPlace: Bool = false
  ) {
    sync(inPlace ? remoteSource.libraryRefreshAction : .sync, stayInPlace: inPlace,
      stateProvider: stateProvider, updateState: updateState, scope: scope)
  }

  public func fastRefresh(
    stateProvider: AppUiStateProvider, updateState: @escaping AppUiStateUpdater,
    scope: TaskScope, preserveLibraryContext: Bool = false
  ) {
    sync(.fastSync, stayInPlace: preserveLibraryContext,
      stateProvider: stateProvider, updateState: updateState, scope: scope)
  }

  private func sync(
    _ action: ServerConnectionAction, stayInPlace: Bool, stateProvider: AppUiStateProvider,
    updateState: @escaping AppUiStateUpdater, scope: TaskScope
  ) {
    let connection = form.connection(stateProvider())
    guard !connection.isConnecting else { return }
    switch remoteSource.prepareRefresh(connection: connection) {
    case .missingSession:
      form.update(updateState) {
        $0.catalogRefreshFailed = false
        $0.message = self.remoteSource.missingSessionMessage(action: action)
        $0.activeAction = nil
        $0.isError = true
      }
    case .invalid(let invalid):
      finishConnection(invalid, updateState, catalogRefreshFailed: invalid.hasStoredSession)
    case .ready(let ready):
      form.update(updateState) {
        $0 = ready.activeConnection
        $0.catalogRefreshFailed = false
        $0.isConnecting = true
        $0.activeAction = action
        $0.syncProgressFraction = self.remoteSource.syncStartProgress.fraction
        $0.syncProgressLabel = self.remoteSource.syncStartProgress.message
        $0.message = self.remoteSource.syncingMessage(action: action)
        $0.isError = false
        $0.availableLibraries = connection.availableLibraries.isEmpty
          ? self.savedLibraries : connection.availableLibraries
      }
      launch(scope) { [self] in
        try await finishSync(ready, action, stayInPlace, updateState)
      }
    }
  }

  private func finishSync(
    _ ready: RemoteSourcePreparation.Ready, _ action: ServerConnectionAction,
    _ stayInPlace: Bool, _ updateState: @escaping AppUiStateUpdater
  ) async throws {
    try Task.checkCancellation()
    // Both paths drain the same queue so a main-actor report cannot overtake earlier
    // off-actor reports. Only wakeups can be coalesced, never the reports themselves.
    let pending = Mutex<[SourceSyncProgress]>([])
    let (wakeups, wake) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
    let drain: @MainActor @Sendable () -> Void = { [self] in
      let batch = pending.withLock { reports in
        defer { reports = [] }
        return reports
      }
      for report in batch { applyProgress(report, action, updateState) }
    }
    @MainActor func deliverOffActorReports() async throws {
      for await _ in wakeups {
        try Task.checkCancellation()
        drain()
      }
    }
    async let delivery: Void = deliverOffActorReports()
    defer { wake.finish() }
    let result = try await remoteSource.executeSync(
      preparation: ready, action: action,
      clearCoverState: { [self] in
        try await MainActor.run {
          try Task.checkCancellation()
          self.covers.refreshSourceAfterCatalogSync(sourceType: self.source, catalogTracksCoverChanges: true)
        }
      },
      onProgress: { report in
        pending.withLock { $0.append(report) }
        if Thread.isMainThread {
          MainActor.assumeIsolated { drain() }
        } else {
          wake.yield()
        }
      })
    wake.finish()
    try await delivery
    try Task.checkCancellation()
    switch result {
    case .success(_, _, _, let libraries, let changed, var connection):
      syncTimes.markSynced(source)
      try await rememberLibraries(ready.request, libraries, clearPages: changed)
      connection.catalogRefreshFailed = false
      connection.activeAction = nil
      connection.availableLibraries = libraries
      updateState { form.afterSync(state: $0, connection: connection, stayInPlace: stayInPlace) }
    case .failure(_, var connection):
      form.update(updateState) {
        // The catalog stays as it was, and its libraries' reading defaults with it.
        connection.availableLibraries = $0.availableLibraries
        $0 = connection
        $0.catalogRefreshFailed = true
        $0.activeAction = nil
      }
    }
  }

  private func applyProgress(
    _ progress: SourceSyncProgress, _ action: ServerConnectionAction,
    _ updateState: AppUiStateUpdater
  ) {
    form.update(updateState) {
      $0.isConnecting = true
      $0.activeAction = action
      $0.syncProgressFraction = self.remoteSource.progressAfter(
        current: $0.syncProgressFraction, reported: progress.fraction)
      $0.syncProgressLabel = progress.message
      $0.message = self.remoteSource.syncingMessage(action: action)
      $0.isError = false
    }
  }

  private func rememberLibraries(
    _ request: any SourceSyncRequest, _ libraries: [Library], clearPages: Bool
  ) async throws {
    guard let lists = libraryLists else { return }
    savedLibraries = libraries
    do {
      try await lists.libraryCacheStore.replaceCachedLibraries(
        sourceType: source, baseUrl: request.baseUrl, username: request.username, libraries: libraries)
    } catch {
      try Task.checkCancellation()
      if isCancellation(error) { throw CancellationError() }
      Logger(subsystem: "yabai", category: "Connection").error("Couldn’t cache server libraries")
    }
    try Task.checkCancellation()
    if clearPages { lists.pageCacheController.clearSourcePageCache(sourceType: source) }
  }

  private func finishConnection(
    _ connection: RemoteSourceConnectionUiState, _ updateState: AppUiStateUpdater,
    catalogRefreshFailed: Bool = false
  ) {
    form.update(updateState) {
      $0 = connection
      $0.catalogRefreshFailed = catalogRefreshFailed
      $0.activeAction = nil
    }
  }
}

private extension RemoteSourceConnectionUiState {
  mutating func restore(_ session: any StoredSourceSession, libraries: [Library]) {
    let known = availableLibraries
    self = withStoredSession(session: session)
    availableLibraries = known.isEmpty ? libraries : known
  }

  mutating func end() {
    isConnecting = false
    activeAction = nil
    message = nil
    isError = false
    password = ""
  }
}
