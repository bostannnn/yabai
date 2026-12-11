import CoreModel
import DataRepository
import FeatureSettings
import Foundation
import Synchronization
import Testing

@testable import AppCore

struct TypedRemoteSourceTest {
  @Test("prepared operation retains its typed request and session after another preparation")
  func retainsTypedPreparation() async throws {
    let source = TestSource()
    let first = try ready(source.prepareConnect(connection: connection))
    let original = source.state.withLock { $0.preparation }
    source.state.withLock {
      $0.preparation.request = TestRequest(
        baseUrl: "https://other.example", username: "other-reader")
    }
    let second = try ready(source.prepareRefresh(connection: connection))
    _ = try await source.executeConnect(preparation: first)
    let executed = try #require(source.state.withLock { $0.executed })
    // Kotlin's assertSame(original, executed) on the whole prepared value: every field, identities kept.
    #expect(executed.isSame(as: original))
    #expect(first.request as? TestRequest === original.request)
    #expect(executed.fallbackSession === original.fallbackSession)
    _ = try await source.executeConnect(preparation: second)
    #expect(source.state.withLock { $0.executed?.isSame(as: $0.preparation) == true })
  }
  @Test("sync forwards action callbacks and progress to the typed implementation")
  func syncForwarding() async throws {
    let source = TestSource()
    let prepared = try ready(source.prepareRefresh(connection: connection))
    let clears = Mutex(0)
    let progress = Mutex<[SourceSyncProgress]>([])
    let result = try await source.executeSync(
      preparation: prepared, action: .fastSync,
      clearCoverState: { clears.withLock { $0 += 1 } },
      onProgress: { value in progress.withLock { $0.append(value) } })
    #expect(source.state.withLock { $0.executed?.isSame(as: $0.preparation) == true })
    #expect(source.state.withLock { $0.action } == .fastSync)
    #expect(clears.withLock { $0 } == 1)
    #expect(progress.withLock { $0 } == [source.syncStartProgress])
    #expect(result == source.syncResult)
  }
  @Test("prepared execution propagates cancellation")
  func cancellation() async throws {
    let source = TestSource()
    let cancellation = CancellationError()
    source.state.withLock { $0.failure = cancellation }
    let prepared = try ready(source.prepareConnect(connection: connection))
    await #expect(throws: CancellationError.self) {
      try await source.executeConnect(preparation: prepared)
    }
  }
  @Test("Swift erased source dispatch and session flow retain nil emissions and synchronous values")
  func erasedSourceAndSessionFlow() async throws {
    let typed = TestSource()
    let source: any RemoteSource = typed
    #expect(source.name == "Kavita")
    #expect(source.libraryRefreshAction == .sync)
    #expect(source.seriesToCloseOnSync.isEmpty)
    #expect(source.capabilities.isEmpty)
    #expect(source.progressAfter(current: 0.6, reported: 0.2) == 0.6)
    #expect(source.syncingMessage(action: .sync) == "Syncing Kavita library.")
    #expect(source.missingSessionMessage(action: .sync) == "Connect to Kavita before syncing the library.")
    #expect(source.sessionFlow.value as? TestSession === TestSession.shared)
    var iterator = source.sessionFlow.makeAsyncIterator()
    let first = try await iterator.next()
    #expect(first != nil)
    #expect(first.flatMap { $0 } as? TestSession === TestSession.shared)
    typed.typedSessionFlow.set(nil)
    #expect(source.sessionFlow.value == nil)
    let empty = try await iterator.next()
    #expect(empty != nil)
    #expect(empty.flatMap { $0 } == nil)
    typed.typedSessionFlow.set(.shared)
    #expect(try await iterator.next().flatMap { $0 } as? TestSession === TestSession.shared)
    let prepared = try ready(source.prepareConnect(connection: connection))
    #expect(try await source.executeConnect(preparation: prepared) == .success(libraryCount: 0, connection: connection))
  }

}
private let connection = RemoteSourceConnectionUiState(source: .KAVITA)
private final class TestRequest: SourceSyncRequest {
  let baseUrl: String, username: String
  init(baseUrl: String, username: String) {
    self.baseUrl = baseUrl
    self.username = username
  }
}
private final class TestSession: StoredSourceSession {
  static let shared = TestSession()
  let sourceType = SourceType.KAVITA
  let displayName = "Test source", baseUrl = "https://example.test", username = "reader"
  let backupBaseUrl: String? = nil, activeBaseUrl: String? = nil
  static func == (lhs: TestSession, rhs: TestSession) -> Bool { lhs === rhs }
}
private final class TestSource: TypedRemoteSource {
  typealias Request = TestRequest
  typealias Session = TestSession
  typealias Prepared = SourceSyncPreparation<Request, Session>.Ready
  struct Preparation: Sendable {
    var request = TestRequest(
      baseUrl: TestSession.shared.baseUrl, username: TestSession.shared.username)
    let fallbackSession = TestSession.shared
  }
  struct State: Sendable {
    var preparation = Preparation()
    var executed: Prepared?
    var action: ServerConnectionAction?
    var failure: CancellationError?
  }
  let state = Mutex(State())
  let sourceType = SourceType.KAVITA
  let capabilities: ModelOrderedSet<SourceCapability> = []
  let typedSessionFlow = CurrentValueFlow<TestSession?>(.shared)
  let syncStartProgress = SourceSyncProgress(message: "Syncing", fraction: 0)
  let syncResult = SourceSyncExecutionResult.success(
    libraryCount: 0, itemCount: 0, supportedFormatCounts: [:], connection: connection)
  func prepareConnectRequest(connection: RemoteSourceConnectionUiState) -> SourceSyncPreparation<
    Request, Session
  > {
    state.withLock {
      .ready(
        request: $0.preparation.request, activeConnection: connection,
        fallbackSession: $0.preparation.fallbackSession, successConnectionMessage: "Connected",
        failurePrefix: "Failed")
    }
  }
  func prepareRefreshRequest(connection: RemoteSourceConnectionUiState) -> SourceSyncPreparation<
    Request, Session
  > {
    prepareConnectRequest(connection: connection)
  }
  func refreshedConnectionState(connection: RemoteSourceConnectionUiState)
    -> RemoteSourceConnectionUiState
  { connection }
  func executeConnectRequest(preparation: Prepared) async throws -> SourceConnectExecutionResult {
    try state.withLock {
      if let failure = $0.failure { throw failure }
      $0.executed = preparation
    }
    return .success(libraryCount: 0, connection: preparation.activeConnection)
  }
  func executeSyncRequest(
    preparation: Prepared, action: ServerConnectionAction,
    clearCoverState: @Sendable () async throws -> Void,
    onProgress: @Sendable (SourceSyncProgress) -> Void
  ) async throws -> SourceSyncExecutionResult {
    state.withLock {
      $0.executed = preparation
      $0.action = action
    }
    try await clearCoverState()
    onProgress(syncStartProgress)
    return syncResult
  }
}
extension SourceSyncPreparation<TestRequest, TestSession>.Ready {
  /// The whole value `prepareConnectRequest` built from `preparation`: request and session by identity.
  fileprivate func isSame(as preparation: TestSource.Preparation) -> Bool {
    request === preparation.request && fallbackSession === preparation.fallbackSession
      && activeConnection == connection && successConnectionMessage == "Connected"
      && failurePrefix == "Failed"
  }
}
private func ready(_ preparation: RemoteSourcePreparation) throws -> RemoteSourcePreparation.Ready {
  guard case .ready(let value) = preparation else { throw TestFailure() }
  return value
}
private struct TestFailure: Error {}
