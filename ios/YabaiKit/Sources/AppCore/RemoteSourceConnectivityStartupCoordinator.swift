import CoreModel
import DataRepository
import Synchronization

/// StateFlow compares maps by value, and Kotlin throwables by identity.
public struct RemoteSourceErrors: Equatable, Sendable {
  private final class Failure: Hashable, Sendable {
    let error: any Error
    init(_ error: any Error) { self.error = error }
    static func == (lhs: Failure, rhs: Failure) -> Bool { lhs === rhs }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
  }
  private var failures: ModelOrderedMap<SourceType, Failure> = [:]
  public var keys: [SourceType] { failures.keys }
  public var isEmpty: Bool { failures.isEmpty }
  public fileprivate(set) subscript(source: SourceType) -> (any Error)? {
    get { failures[source]?.error }
    set { failures[source] = newValue.map(Failure.init) }
  }
}

/// Read-only view shared by the state owner and the download controller.
public struct RemoteSourceErrorsFlow: AsyncSequence, Sendable {
  fileprivate let state = CurrentValueFlow(RemoteSourceErrors())
  public var value: RemoteSourceErrors { state.value }
  public func makeAsyncIterator() -> ModelFlow<RemoteSourceErrors>.AsyncIterator {
    state.makeAsyncIterator()
  }
}

/// One instance shared by app state and downloads.
public final class RemoteSourceConnectivityStartupCoordinator: Sendable {
  private let healthChecks: [any RemoteSourceHealthCheck]
  private let policy: RemoteSourceConnectivityPolicy
  private let checkedConfiguredSources = Mutex(false)
  public let sourceErrorsFlow = RemoteSourceErrorsFlow()

  public init(
    healthChecks: [any RemoteSourceHealthCheck],
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    self.healthChecks = healthChecks
    policy = remoteSourceConnectivityPolicy
  }

  public func checkConfiguredSources() async throws {
    try Task.checkCancellation()
    let first = checkedConfiguredSources.withLock { checked in
      defer { checked = true }
      return !checked
    }
    guard first else { try Task.checkCancellation(); return }
    try await withThrowingTaskGroup(of: Void.self) { group in
      for check in healthChecks where check.consumeStartupProbeBudget() {
        try Task.checkCancellation()
        beginCheck(check.sourceType)
        group.addTask { [self] in _ = try await checkSource(check) }
      }
      // awaitAll has no consumed results here. A throwing next cancels and joins the siblings.
      while try await group.next() != nil {}
    }
    try Task.checkCancellation()
  }

  public func retrySource(sourceType: SourceType) async throws -> RemoteSourceConnectivityProbeResult {
    try Task.checkCancellation()
    guard let check = healthChecks.first(where: { $0.sourceType == sourceType }) else {
      return .noHealthCheck
    }
    beginCheck(check.sourceType)
    return try await checkSource(check)
  }

  // Register probes in list order, before their first suspension. The policy keeps insertion order.
  private func beginCheck(_ source: SourceType) {
    policy.markChecking(source)
    sourceErrorsFlow.state.update { $0[source] = nil }
  }

  private func checkSource(_ check: any RemoteSourceHealthCheck) async throws
    -> RemoteSourceConnectivityProbeResult
  {
    try Task.checkCancellation()
    let source = check.sourceType
    let result = try await runSuspendCatching { try await check.check() }
    try Task.checkCancellation()
    switch result {
    case .success(.notConfigured):
      policy.clear(source)
      return .notConfigured
    case .success(.online):
      policy.markReachable(source)
      return .online
    case .failure(let error):
      if isRemoteServerAddressRetryableFailure(error) {
        policy.markUnavailable(source)
        return .offline(error)
      }
      policy.clear(source)
      sourceErrorsFlow.state.update { $0[source] = error }
      return .failed(error)
    }
  }

  public func currentStates() -> ModelOrderedMap<SourceType, SourceConnectivityState> {
    policy.reachabilityFlow.value
  }
}
