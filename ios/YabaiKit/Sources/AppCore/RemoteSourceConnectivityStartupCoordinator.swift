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
  private typealias PendingProbe = @Sendable () async throws -> RemoteSourceConnectivityProbeResult
  private let healthChecks: [any RemoteSourceHealthCheck]
  private let policy: RemoteSourceConnectivityPolicy
  private let checkedConfiguredSources = Mutex(false)
  private let askedForScreen = Mutex<Set<SourceType>>([])
  public let sourceErrorsFlow = RemoteSourceErrorsFlow()

  public init(
    healthChecks: [any RemoteSourceHealthCheck],
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    self.healthChecks = healthChecks
    policy = remoteSourceConnectivityPolicy
  }

  public func checkConfiguredSources() async throws {
    try await beginConfiguredChecks()()
  }

  // Register the probes synchronously, then let the caller run the checks on its scope.
  func beginConfiguredChecks() throws -> @Sendable () async throws -> Void {
    try Task.checkCancellation()
    let first = checkedConfiguredSources.withLock { checked in
      defer { checked = true }
      return !checked
    }
    guard first else { return { try Task.checkCancellation() } }
    var checks: [PendingProbe] = []
    for check in healthChecks where check.consumeStartupProbeBudget() {
      try Task.checkCancellation()
      if case .pending(let run) = beginCheck(check) { checks.append(run) }
    }
    return { [checks, self] in try await runChecks(checks) }
  }

  private func runChecks(_ checks: [PendingProbe]) async throws {
    try await withThrowingTaskGroup(of: Void.self) { group in
      for check in checks {
        try Task.checkCancellation()
        group.addTask { _ = try await check() }
      }
      // awaitAll has no consumed results here. A throwing next cancels and joins the siblings.
      while try await group.next() != nil {}
    }
    try Task.checkCancellation()
  }

  /// Something on the screen needs the server, such as a cover that isn't stored yet, and nobody has talked to it since
  /// the app started. After a recent sync the app asks no server at its start, so this is the first question, asked once.
  func checkForScreen(_ source: SourceType) async throws {
    guard policy.reachabilityFor(source) == .Unknown,
      askedForScreen.withLock({ $0.insert(source).inserted }) else { return }
    _ = try await retrySource(sourceType: source)
  }

  public func retrySource(sourceType: SourceType, askedByUser: Bool = false) async throws -> RemoteSourceConnectivityProbeResult {
    try Task.checkCancellation()
    return try await beginRetry(sourceType, askedByUser: askedByUser).result()
  }

  func beginRetry(_ source: SourceType, askedByUser: Bool = false) -> RemoteSourceProbe<RemoteSourceConnectivityProbeResult> {
    guard let check = healthChecks.first(where: { $0.sourceType == source }) else {
      return .immediate(.noHealthCheck)
    }
    return beginCheck(check, askedByUser: askedByUser)
  }

  // Register probes in list order, before their first suspension. The policy keeps insertion order.
  private func beginCheck(_ check: any RemoteSourceHealthCheck, askedByUser: Bool = false) -> RemoteSourceProbe<RemoteSourceConnectivityProbeResult> {
    let source = check.sourceType
    policy.markChecking(source)
    sourceErrorsFlow.state.update { $0[source] = nil }
    let deadline = ContinuousClock.now.advanced(by: .milliseconds(600))
    switch check.beginCheck() {
    case .immediate(let value):
      return .immediate(finish(source, .success(value)))
    case .pending(let run):
      return .pending { [self] in
        try Task.checkCancellation()
        let result = try await runSuspendCatching(run)
        try Task.checkCancellation()
        if askedByUser, case .failure = result {
          try await Task.sleep(until: deadline, clock: .continuous)
          try Task.checkCancellation()
        }
        return finish(source, result)
      }
    }
  }

  private func finish(_ source: SourceType, _ result: Result<RemoteSourceHealthCheckResult, any Error>)
    -> RemoteSourceConnectivityProbeResult
  {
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
