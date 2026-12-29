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
  /// What the source goes back to if every check of it is cancelled. Checks that join a running one share its round.
  private final class Round: Sendable {
    let previous: SourceConnectivityState?
    let error: (any Error)?
    init(previous: SourceConnectivityState?, error: (any Error)?) {
      self.previous = previous
      self.error = error
    }
  }
  private final class Probe: Sendable {
    let round: Round
    init(_ round: Round) { self.round = round }
  }
  private struct Active: Sendable {
    let probe: Probe
    var followUp: (@Sendable () -> Void)?
  }
  private let active = Mutex<[SourceType: [Active]]>([:])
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
      if case .pending(let run) = beginCheck(check) { checks.append(run) }
    }
    return { [checks, self] in try await runChecks(checks) }
  }

  private func runChecks(_ checks: [PendingProbe]) async throws {
    try await withThrowingTaskGroup(of: Void.self) { group in
      // Even a cancelled child must enter its probe to undo synchronous registration.
      for check in checks {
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
    do {
      try await checkIfUnknown(source)
    } catch {
      _ = askedForScreen.withLock { $0.remove(source) }
      throw error
    }
  }

  /// Asks a server nobody has talked to yet. Several callers can find it unknown at once: a download asks when it is
  /// queued and again when it is scheduled. Looking and registering are one step, so only the first of them asks.
  func checkIfUnknown(_ source: SourceType) async throws {
    try Task.checkCancellation()
    guard let check = healthChecks.first(where: { $0.sourceType == source }) else { return }
    let probe = active.withLock { active in
      policy.reachabilityFor(source) == .Unknown ? register(source, in: &active) : nil
    }
    if let probe { _ = try await start(check, probe).result() }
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

  // Decide under the same lock as completion so a path change cannot fall between
  // observing Checking and registering the follow-up. Repeated changes coalesce.
  func sourcesOnNewConnection(followUp: @escaping @Sendable (SourceType) -> Void) -> [SourceType] {
    active.withLock { active in
      for source in active.keys where source != .LOCAL {
        guard let last = active[source]?.indices.last else { continue }
        active[source]?[last].followUp = { followUp(source) }
      }
      return policy.reachabilityFlow.value.compactMap { source, status in
        source != .LOCAL && status == .Offline && active[source] == nil ? source : nil
      }
    }
  }

  // Register probes in list order, before their first suspension. The policy keeps insertion order.
  private func beginCheck(_ check: any RemoteSourceHealthCheck, askedByUser: Bool = false) -> RemoteSourceProbe<RemoteSourceConnectivityProbeResult> {
    start(check, active.withLock { register(check.sourceType, in: &$0) }, askedByUser: askedByUser)
  }

  private func register(_ source: SourceType, in active: inout [SourceType: [Active]]) -> Probe {
    // An overlapping retry inherits the last stable state, never another probe's Checking.
    let state = policy.reachabilityFlow.value[source]
    let checking = state == .Checking
    let joined = checking ? active[source]?.last?.probe.round : nil
    let probe = Probe(joined ?? Round(
      previous: checking ? nil : state, error: checking ? nil : sourceErrorsFlow.value[source]))
    active[source, default: []].append(Active(probe: probe))
    policy.markChecking(source)
    sourceErrorsFlow.state.update { $0[source] = nil }
    return probe
  }

  private func start(
    _ check: any RemoteSourceHealthCheck, _ probe: Probe, askedByUser: Bool = false
  ) -> RemoteSourceProbe<RemoteSourceConnectivityProbeResult> {
    let source = check.sourceType
    let deadline = ContinuousClock.now.advanced(by: .milliseconds(600))
    switch check.beginCheck() {
    case .immediate(let value):
      return .immediate(complete(source, probe, .success(value)))
    case .pending(let run):
      return .pending { [self] in
        do {
          try Task.checkCancellation()
          let result = try await runSuspendCatching(run)
          try Task.checkCancellation()
          if askedByUser, case .failure = result {
            try await Task.sleep(until: deadline, clock: .continuous)
            try Task.checkCancellation()
          }
          return complete(source, probe, result)
        } catch {
          _ = complete(source, probe, nil)
          throw error
        }
      }
    }
  }

  private func complete(
    _ source: SourceType, _ probe: Probe, _ result: Result<RemoteSourceHealthCheckResult, any Error>?
  ) -> RemoteSourceConnectivityProbeResult {
    var followUp: (@Sendable () -> Void)?
    let outcome = active.withLock { active -> RemoteSourceConnectivityProbeResult in
      // Only the newest check publishes, but each caller needs its own answer.
      guard active[source]?.last?.probe === probe else {
        active[source]?.removeAll { $0.probe === probe }
        return result.map { finish(source, $0, publish: false) } ?? .noHealthCheck
      }
      followUp = active[source]?.removeLast().followUp
      // A completed check or a change of network supersedes all older checks.
      // On cancellation alone the previous running check can still settle the source.
      if result != nil || followUp != nil || active[source]?.isEmpty == true {
        active[source] = nil
      }
      if let result, followUp == nil { return finish(source, result, publish: true) }
      // The check it joined goes on, and still has to find the source being checked.
      if active[source]?.contains(where: { $0.probe.round === probe.round }) == true { return .noHealthCheck }
      // Cancellation or a probe of a superseded network. Preserve independent sync updates.
      if policy.cancelChecking(source, probe.round.previous) {
        sourceErrorsFlow.state.update { $0[source] = probe.round.error }
      }
      return result.map { finish(source, $0, publish: false) } ?? .noHealthCheck
    }
    followUp?()
    return outcome
  }

  private func finish(
    _ source: SourceType, _ result: Result<RemoteSourceHealthCheckResult, any Error>, publish: Bool
  )
    -> RemoteSourceConnectivityProbeResult
  {
    if publish { sourceErrorsFlow.state.update { $0[source] = nil } }
    switch result {
    case .success(.notConfigured):
      if publish { policy.finishChecking(source, nil) }
      return .notConfigured
    case .success(.online):
      if publish { policy.finishChecking(source, .Online) }
      return .online
    case .failure(let error):
      if isRemoteServerAddressRetryableFailure(error) {
        if publish { policy.finishChecking(source, .Offline) }
        return .offline(error)
      }
      if publish, policy.finishChecking(source, nil) {
        sourceErrorsFlow.state.update { $0[source] = error }
      }
      return .failed(error)
    }
  }

  public func currentStates() -> ModelOrderedMap<SourceType, SourceConnectivityState> {
    policy.reachabilityFlow.value
  }
}
