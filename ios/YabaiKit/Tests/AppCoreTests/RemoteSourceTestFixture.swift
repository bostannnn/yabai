import AppCore
import CoreCommon
import CoreModel
import DataRepository
import FeatureSettings
import Foundation
import Synchronization

struct FixtureSession: StoredSourceSession {
  let sourceType: SourceType
  var displayName: String
  let baseUrl: String
  let username = "reader"
  var backupBaseUrl: String?
  var activeBaseUrl: String?

  init(_ source: SourceType, backup: Bool = false) {
    sourceType = source
    displayName = source == .KAVITA ? "Kavita" : "Grimmory"
    let host = rootLower(displayName)
    baseUrl = "https://\(host).example"
    if backup { backupBaseUrl = "https://backup.\(host).example" }
  }
}

struct FixtureRequest: SourceSyncRequest {
  let baseUrl: String
  let backupBaseUrl: String
  let username: String
}

/// AppCore tests end at the typed source boundary. Record the requests that would reach each syncer.
final class FixtureRemoteSource: TypedRemoteSource {
  typealias Request = FixtureRequest
  typealias Session = FixtureSession
  typealias Prepared = SourceSyncPreparation<Request, Session>.Ready

  let sourceType: SourceType
  let typedSessionFlow: CurrentValueFlow<Session?>
  let libraryRefreshAction = ServerConnectionAction.fastSync
  let syncStartProgress = SourceSyncProgress(message: "Connecting", fraction: 0.1)
  let calls = Mutex<[(ServerConnectionAction, Request)]>([])
  let connectError = Mutex<(any Error)?>(nil)
  let invalid = Mutex(false)
  let failed = Mutex(false)
  let mainActorProgress = Mutex<(@MainActor @Sendable (@Sendable (SourceSyncProgress) -> Void) -> Void)?>(nil)

  init(_ type: SourceType, backup: Bool) {
    sourceType = type
    typedSessionFlow = CurrentValueFlow(Session(type, backup: backup))
  }
  var seriesToCloseOnSync: ModelOrderedSet<SourceType> { sourceType == .KAVITA ? [.KAVITA] : [] }
  func requests(_ action: ServerConnectionAction) -> [Request] {
    calls.withLock { $0.filter { $0.0 == action }.map(\.1) }
  }
  func syncingMessage(action: ServerConnectionAction) -> String {
    if sourceType == .KAVITA && action == .fastSync { return "Fast syncing Kavita library." }
    return "Syncing \(name) library."
  }
  func missingSessionMessage(action: ServerConnectionAction) -> String {
    if sourceType == .KAVITA && action == .fastSync {
      return "Connect to Kavita before fast syncing the library."
    }
    return "Connect to \(name) before syncing the library."
  }
  func refreshedConnectionState(connection: RemoteSourceConnectionUiState)
    -> RemoteSourceConnectionUiState
  {
    refreshedRemoteConnectionState(
      connection: connection, baseUrl: connection.baseUrl, backupBaseUrl: connection.backupBaseUrl,
      username: connection.username,
      copyHasStoredSession: { current, stored in
        var next = current
        next.hasStoredSession = stored
        return next
      },
      matchingStoredSession: { primary, backup, username -> Session? in
        guard let session = self.typedSessionFlow.value,
          session.matchesServerIdentity(baseUrl: primary, backupBaseUrl: backup, username: username)
        else { return nil }
        return session
      })
  }

  func prepareConnectRequest(connection: RemoteSourceConnectionUiState)
    -> SourceSyncPreparation<Request, Session>
  {
    if invalid.withLock({ $0 }) {
      var next = connection
      next.message = "Invalid address"
      next.isError = true
      return .invalid(connection: next)
    }
    let request = Request(
      baseUrl: connection.baseUrl, backupBaseUrl: connection.backupBaseUrl, username: connection.username)
    return .ready(request: request, activeConnection: connection, fallbackSession: typedSessionFlow.value,
      successConnectionMessage: "Connected", failurePrefix: "Failed")
  }
  func prepareRefreshRequest(connection: RemoteSourceConnectionUiState)
    -> SourceSyncPreparation<Request, Session>
  {
    guard let session = typedSessionFlow.value else { return .missingSession }
    return prepareConnectRequest(connection: connection.withStoredSession(session: session))
  }

  func executeConnectRequest(preparation: Prepared) async throws -> SourceConnectExecutionResult {
    calls.withLock { $0.append((.connect, preparation.request)) }
    if let error = connectError.withLock({ $0 }) { throw error }
    var next = preparation.activeConnection
    if failed.withLock({ $0 }) {
      next.isError = true
      next.message = "Connect failed"
      return .failure(message: "Connect failed", connection: next)
    }
    next.password = ""
    next.hasStoredSession = true
    next.isConnecting = false
    if sourceType == .KAVITA {
      next.syncProgressFraction = nil
      next.syncProgressLabel = nil
    }
    next.message = preparation.successConnectionMessage
    next.isError = false
    let libraries = sourceType == .KAVITA ? [comicsLibrary] : []
    return .success(libraryCount: libraries.count, availableLibraries: libraries, connection: next)
  }
  func executeSyncRequest(
    preparation: Prepared, action: ServerConnectionAction,
    clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (SourceSyncProgress) -> Void
  ) async throws -> SourceSyncExecutionResult {
    calls.withLock { $0.append((action, preparation.request)) }
    if let report = mainActorProgress.withLock({ $0 }) {
      await report(onProgress)
    } else {
      onProgress(.init(message: "Library", fraction: 0.7))
      onProgress(.init(message: "Books", fraction: 0.4))
    }
    var next = preparation.activeConnection
    if failed.withLock({ $0 }) {
      next.message = "Sync failed"
      next.isError = true
      return .failure(message: "Sync failed", connection: next)
    }
    if action == .sync { try await clearCoverState() }
    next.message = "Synced"
    return .success(libraryCount: 1, itemCount: 0, supportedFormatCounts: [:],
      availableLibraries: sourceType == .KAVITA ? [comicsLibrary] : [],
      hasCatalogChanges: action == .sync, connection: next)
  }
}

final class FixtureLibraryCache: RemoteLibraryCacheStore {
  struct Account: Hashable {
    let source: SourceType
    let url: [UInt16]
    let user: [UInt16]
  }
  let saved = Mutex<[Account: [Library]]>([:])
  let reads = Mutex(0)
  let beforeRead = Mutex<@Sendable () async throws -> Void>({})
  let failWrite = Mutex(false)
  func getCachedLibraries(sourceType: SourceType, baseUrl: String, username: String) async throws
    -> [Library]
  {
    reads.withLock { $0 += 1 }
    try await beforeRead.withLock { $0 }()
    let key = Account(source: sourceType, url: textKey(baseUrl), user: textKey(username))
    return saved.withLock { $0[key] ?? [] }
  }
  func replaceCachedLibraries(
    sourceType: SourceType, baseUrl: String, username: String, libraries: [Library]
  ) async throws {
    if failWrite.withLock({ $0 }) { throw CocoaError(.fileWriteOutOfSpace) }
    let key = Account(source: sourceType, url: textKey(baseUrl), user: textKey(username))
    saved.withLock { $0[key] = libraries }
  }
}

final class FixturePageCache: ComicPageSourceCacheController {
  let cleared = Mutex<[SourceType]>([])
  var clearedSourceTypes: [SourceType] { cleared.withLock { $0 } }
  func clearSourcePageCache(sourceType: SourceType) { cleared.withLock { $0.append(sourceType) } }
}

@MainActor final class RemoteSourceTestFixture {
  let scope = TaskScope()
  let kavita: FixtureRemoteSource
  let grimmory: FixtureRemoteSource
  let sources: KeyValuePairs<SourceType, any RemoteSource>
  let pages = FixturePageCache()
  let libraries = FixtureLibraryCache()
  let factory: RemoteSourceConnectionControllerFactory
  let coordinator: AppRemoteSourcesCoordinator
  var state = AppUiState(topLevel: .Settings, selectedItemId: "open-item",
    selectedSeriesKeys: [.KAVITA: "kavita-series"])
  var published: [AppUiState] = []
  var stateProvider: AppUiStateProvider { { self.state } }
  var updateState: AppUiStateUpdater {
    { transform in
      self.state = transform(self.state)
      self.published.append(self.state)
    }
  }

  init(backup: Bool = false) {
    kavita = FixtureRemoteSource(.KAVITA, backup: backup)
    grimmory = FixtureRemoteSource(.GRIMMORY, backup: backup)
    sources = [.KAVITA: kavita, .GRIMMORY: grimmory]
    factory = RemoteSourceConnectionControllerFactory(
      remoteCoverController: coverController(TestCoverSource(), scope),
      sourceSyncTimes: SourceSyncTimeStore(suiteName: nil), remoteLibraryCacheStore: libraries,
      comicPageSourceCacheController: pages)
    coordinator = AppRemoteSourcesCoordinator(sources: sources, controllerFactory: factory)
    coordinator.initialize(updateState: updateState)
  }
  func drain() async throws { try await drainReaderScope(scope) }
}
