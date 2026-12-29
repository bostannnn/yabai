@testable import AppCore
import CoreModel
import DataRepository
import Foundation
import Synchronization
import Testing

private final class FakeRemoteSourceHealthCheck: RemoteSourceHealthCheck {
  let sourceType: SourceType
  private let budget: Mutex<Int>
  private let calls = Mutex(0)
  private let operation: @Sendable () async throws -> RemoteSourceHealthCheckResult
  var callCount: Int { calls.withLock { $0 } }

  init(
    _ source: SourceType = .KAVITA, startupProbeBudget: Int = 0,
    operation: @escaping @Sendable () async throws -> RemoteSourceHealthCheckResult = { .online }
  ) {
    sourceType = source
    budget = Mutex(startupProbeBudget)
    self.operation = operation
  }
  func consumeStartupProbeBudget() -> Bool {
    budget.withLock {
      guard $0 > 0 else { return false }
      $0 -= 1
      return true
    }
  }
  func beginCheck() -> RemoteSourceProbe<RemoteSourceHealthCheckResult> {
    .pending { [self] in
      calls.withLock { $0 += 1 }
      return try await operation()
    }
  }
}

struct RemoteSourceConnectivityStartupCoordinatorTest {
  private let policy = RemoteSourceConnectivityPolicy()
  private var timeout: URLError {
    URLError(.timedOut, userInfo: [NSLocalizedDescriptionKey: "timeout"])
  }
  private func coordinator(_ checks: any RemoteSourceHealthCheck...)
    -> RemoteSourceConnectivityStartupCoordinator
  {
    .init(healthChecks: checks, remoteSourceConnectivityPolicy: policy)
  }

  @Test func manyWhoFindAServerUnknownAskItOnce() async throws {
    for _ in 0..<200 {
      policy.clear(.KAVITA)
      let check = FakeRemoteSourceHealthCheck { await Task.yield(); return .online }
      let c = coordinator(check)
      try await withThrowingTaskGroup(of: Void.self) { group in
        for _ in 0..<8 { group.addTask { try await c.checkIfUnknown(.KAVITA) } }
        try await group.waitForAll()
      }
      #expect(check.callCount == 1)
      #expect(policy.reachabilityFor(.KAVITA) == .Online)
    }
  }

  @Test func cancelledRetryRestoresOffline() async throws {
    policy.markUnavailable(.KAVITA)
    let c = coordinator(FakeRemoteSourceHealthCheck { throw CancellationError() })
    await #expect(throws: CancellationError.self) { try await c.retrySource(sourceType: .KAVITA) }
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
  }

  @Test(arguments: [nil, SourceConnectivityState.Offline, .Online])
  func cancellingNewerRetryLetsRunningCheckPublish(before: SourceConnectivityState?) async throws {
    switch before {
    case .Offline: policy.markUnavailable(.KAVITA)
    case .Online: policy.markReachable(.KAVITA)
    default: break
    }
    let started = ReaderTestGate()
    let release = ReaderTestGate()
    let c = coordinator(FakeRemoteSourceHealthCheck {
      if started.opened.value { throw CancellationError() }
      started.open()
      try await release.wait()
      return .online
    })
    async let older = c.retrySource(sourceType: .KAVITA)
    try await started.wait()
    await #expect(throws: CancellationError.self) { try await c.retrySource(sourceType: .KAVITA) }
    #expect(policy.reachabilityFor(.KAVITA) == .Checking)
    release.open()
    _ = try await older
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
  }

  @Test func aCancelledCheckLeavesANewerFailureOfASyncAlone() async throws {
    policy.markReachable(.KAVITA)
    let started = ReaderTestGate()
    let c = coordinator(FakeRemoteSourceHealthCheck {
      started.open()
      try await Task.sleep(for: .seconds(5))
      return .online
    })
    let check = Task { try await c.retrySource(sourceType: .KAVITA) }
    try await started.wait()
    policy.markUnavailable(.KAVITA)
    check.cancel()
    await #expect(throws: CancellationError.self) { try await check.value }
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
  }

  /// The older check began before the sync. Its failure says less than the sync's success.
  @Test func anOlderFailureCannotUndoASyncBehindACancelledCheck() async throws {
    let started = ReaderTestGate()
    let release = ReaderTestGate()
    let c = coordinator(FakeRemoteSourceHealthCheck {
      if started.opened.value { throw CancellationError() }
      started.open()
      try await release.wait()
      throw timeout
    })
    async let older = c.retrySource(sourceType: .KAVITA)
    try await started.wait()
    policy.markReachable(.KAVITA)
    await #expect(throws: CancellationError.self) { try await c.retrySource(sourceType: .KAVITA) }
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    release.open()
    _ = try await older
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
  }

  @Test(arguments: [false, true])
  func retryReturnsOnlineEvenWhenNotPublished(networkChanged: Bool) async throws {
    policy.markUnavailable(.KAVITA)
    let c = coordinator(FakeRemoteSourceHealthCheck())
    let retry = c.beginRetry(.KAVITA)
    let followedUp = Mutex(false)
    if networkChanged {
      _ = c.sourcesOnNewConnection { _ in followedUp.withLock { $0 = true } }
    } else {
      _ = try await c.retrySource(sourceType: .KAVITA)
      policy.markUnavailable(.KAVITA)
    }
    let answer = try await retry.result()
    if case .online = answer {} else { Issue.record("Expected online, got \(answer)") }
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
    #expect(followedUp.withLock { $0 } == networkChanged)
  }

  @Test func olderFailureCannotUndoNewerSuccess() async throws {
    let started = ReaderTestGate()
    let release = ReaderTestGate()
    let c = coordinator(FakeRemoteSourceHealthCheck {
      if started.opened.value { return .online }
      started.open()
      try await release.wait()
      throw timeout
    })
    async let older = c.retrySource(sourceType: .KAVITA)
    try await started.wait()
    _ = try await c.retrySource(sourceType: .KAVITA)
    release.open()
    _ = try await older
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
  }

  @Test func cancellingOverlappingRetriesRestoresStableState() async throws {
    policy.markReachable(.KAVITA)
    let started = ReaderTestGate()
    let c = coordinator(FakeRemoteSourceHealthCheck {
      started.open()
      try await Task.sleep(for: .seconds(5))
      return .online
    })
    let older = c.beginRetry(.KAVITA)
    let newer = Task { try await c.retrySource(sourceType: .KAVITA) }
    try await started.wait()
    newer.cancel()
    await #expect(throws: CancellationError.self) { try await newer.value }
    #expect(policy.reachabilityFor(.KAVITA) == .Checking)
    let late = Task { try await older.result() }
    late.cancel()
    await #expect(throws: CancellationError.self) { try await late.value }
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
  }

  /// A sync or an opened book can settle the source while a check is still waiting for its answer.
  private func checkSettledMeanwhile(
    by settle: () -> Void, answer: Result<RemoteSourceHealthCheckResult, any Error>
  ) async throws -> RemoteSourceConnectivityStartupCoordinator {
    let started = ReaderTestGate()
    let release = ReaderTestGate()
    let c = coordinator(FakeRemoteSourceHealthCheck {
      started.open()
      try await release.wait()
      return try answer.get()
    })
    async let check: Void = c.checkForScreen(.KAVITA)
    try await started.wait()
    #expect(policy.reachabilityFor(.KAVITA) == .Checking)
    settle()
    release.open()
    try await check
    return c
  }

  @Test func aLateFailureCannotTakeASyncedServerOffline() async throws {
    let c = try await checkSettledMeanwhile(by: { policy.markReachable(.KAVITA) }, answer: .failure(timeout))
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    #expect(c.sourceErrorsFlow.value.isEmpty)
  }

  @Test func aLateRefusalCannotUnsettleASyncedServer() async throws {
    let refused = NSError(domain: "test", code: 1)
    let c = try await checkSettledMeanwhile(by: { policy.markReachable(.KAVITA) }, answer: .failure(refused))
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    #expect(c.sourceErrorsFlow.value.isEmpty)
  }

  @Test func anAnswerFromTheServerEndsOfflineButNotADisconnect() async throws {
    _ = try await checkSettledMeanwhile(by: { policy.markUnavailable(.KAVITA) }, answer: .success(.online))
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    policy.clear(.KAVITA)
    _ = try await checkSettledMeanwhile(by: { policy.clear(.KAVITA) }, answer: .success(.online))
    #expect(policy.reachabilityFor(.KAVITA) == .Unknown)
  }

  @Test func aCheckStartedAfterASyncGoesBackToOnlineWhenCancelled() async throws {
    policy.markUnavailable(.KAVITA)
    let release = ReaderTestGate()
    let c = coordinator(FakeRemoteSourceHealthCheck {
      try await release.wait()
      return .online
    })
    let older = c.beginRetry(.KAVITA)
    policy.markReachable(.KAVITA)
    let newer = Task { try await c.retrySource(sourceType: .KAVITA) }
    while policy.reachabilityFor(.KAVITA) != .Checking { await Task.yield() }
    newer.cancel()
    await #expect(throws: CancellationError.self) { try await newer.value }
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    release.open()
    _ = try await older.result()
  }

  @Test("startup probe skips configured source without startup budget")
  func startupProbeSkipsConfiguredSourceWithoutStartupBudget() async throws {
    let check = FakeRemoteSourceHealthCheck()
    try await coordinator(check).checkConfiguredSources()
    #expect(policy.reachabilityFor(.KAVITA) == .Unknown)
    #expect(check.callCount == 0)
  }

  @Test("startup probe consumes budget and marks configured source online")
  func startupProbeConsumesBudgetAndMarksConfiguredSourceOnline() async throws {
    let check = FakeRemoteSourceHealthCheck(startupProbeBudget: 1)
    try await coordinator(check).checkConfiguredSources()
    #expect(policy.reachabilityFor(.KAVITA) == .Online)
    #expect(check.callCount == 1)
  }

  @Test("startup probe marks source offline for retryable network failure")
  func startupProbeMarksSourceOfflineForRetryableNetworkFailure() async throws {
    let c = coordinator(FakeRemoteSourceHealthCheck(startupProbeBudget: 1) { throw timeout })
    try await c.checkConfiguredSources()
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
    #expect(c.sourceErrorsFlow.value[.KAVITA] == nil)
  }

  @Test func userRetryShowsCheckingBeforeRefusal() async throws {
    policy.markUnavailable(.KAVITA)
    let c = coordinator(FakeRemoteSourceHealthCheck { throw timeout })
    let start = ContinuousClock.now
    async let result = c.retrySource(sourceType: .KAVITA, askedByUser: true)
    try await Task.sleep(for: .milliseconds(100))
    let seen = policy.reachabilityFor(.KAVITA)
    // A busy machine can wake up after the 600 ms are over; only an earlier look says anything.
    if start.duration(to: .now) < .milliseconds(600) { #expect(seen == .Checking) }
    guard case .offline = try await result else { Issue.record("Expected offline"); return }
    #expect(start.duration(to: .now) >= .milliseconds(600))
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
  }

  @Test("retry source returns offline probe failure")
  func retrySourceReturnsOfflineProbeFailure() async throws {
    let c = coordinator(FakeRemoteSourceHealthCheck { throw timeout })
    let result = try await c.retrySource(sourceType: .KAVITA)
    #expect(policy.reachabilityFor(.KAVITA) == .Offline)
    guard case .offline(let error) = result else { Issue.record("Expected offline"); return }
    #expect(error.localizedDescription == "timeout")
  }

  @Test("startup probe surfaces auth or protocol failure without classifying source online or offline")
  func startupProbeSurfacesAuthOrProtocolFailureWithoutClassifyingSourceOnlineOrOffline() async throws {
    let failure = NSError(domain: "auth", code: 401, userInfo: [NSLocalizedDescriptionKey: "Unauthorized"])
    let c = coordinator(FakeRemoteSourceHealthCheck(startupProbeBudget: 1) { throw failure })
    try await c.checkConfiguredSources()
    #expect(policy.reachabilityFor(.KAVITA) == .Unknown)
    #expect(c.sourceErrorsFlow.value[.KAVITA] as NSError? === failure)
  }

  @Test("startup probe leaves source untracked when no session is configured")
  func startupProbeLeavesSourceUntrackedWhenNoSessionIsConfigured() async throws {
    let c = coordinator(FakeRemoteSourceHealthCheck(startupProbeBudget: 1) { .notConfigured })
    try await c.checkConfiguredSources()
    #expect(c.currentStates()[.KAVITA] == nil)
  }

  @Test("startup probe only runs once")
  func startupProbeOnlyRunsOnce() async throws {
    let check = FakeRemoteSourceHealthCheck(startupProbeBudget: 2)
    let c = coordinator(check)
    try await c.checkConfiguredSources()
    try await c.checkConfiguredSources()
    #expect(check.callCount == 1)
  }

  @Test("startup probe does not call configured source APIs without source budget")
  func startupProbeDoesNotCallConfiguredSourceApisWithoutSourceBudget() async throws {
    // Both configured checks default to zero budget. With valid tokens the first would
    // fetch libraries and the second would refresh. Neither may enter check() at all.
    let kavita = FakeRemoteSourceHealthCheck(.KAVITA)
    let grimmory = FakeRemoteSourceHealthCheck(.GRIMMORY)
    let c = coordinator(kavita, grimmory)
    try await c.checkConfiguredSources()
    #expect(kavita.callCount == 0)
    #expect(grimmory.callCount == 0)
    #expect(c.currentStates().isEmpty)
  }

  @Test func addedCancelledProbeLeavesNoSourceErrorAndCancelsSibling() async throws {
    let started = ReaderTestGate()
    let cancelled = ReaderTestGate()
    let first = FakeRemoteSourceHealthCheck(startupProbeBudget: 1) {
      try await started.wait()
      throw URLError(.cancelled)
    }
    let second = FakeRemoteSourceHealthCheck(.GRIMMORY, startupProbeBudget: 1) {
      started.open()
      defer { if Task.isCancelled { cancelled.open() } }
      try await Task.sleep(for: .seconds(5))
      return .online
    }
    let c = coordinator(first, second)
    await #expect(throws: CancellationError.self) { try await c.checkConfiguredSources() }
    #expect(cancelled.opened.value)
    #expect(c.sourceErrorsFlow.value.isEmpty)
    #expect(policy.reachabilityFor(.KAVITA) == .Unknown)
    #expect(policy.reachabilityFor(.GRIMMORY) == .Unknown)
  }

  @Test func addedRetryClearsOldErrorAndIgnoresStartupBudget() async throws {
    let failed = Mutex(true)
    let c = coordinator(FakeRemoteSourceHealthCheck {
      if failed.withLock({ $0 }) { throw PersistenceTestError.expected }
      return .online
    })
    guard case .failed = try await c.retrySource(sourceType: .KAVITA) else {
      Issue.record("Expected a source error")
      return
    }
    #expect(c.sourceErrorsFlow.value.keys == [.KAVITA])
    failed.withLock { $0 = false }
    guard case .online = try await c.retrySource(sourceType: .KAVITA),
      case .noHealthCheck = try await c.retrySource(sourceType: .LOCAL)
    else { Issue.record("Unexpected retry result"); return }
    #expect(c.sourceErrorsFlow.value.isEmpty)
    #expect(c.currentStates() == [.KAVITA: .Online])
  }

  @Test func addedConcurrentStartupHonorsBudgetOnceAndPreservesCheckOrder() async throws {
    let g = FakeRemoteSourceHealthCheck(.GRIMMORY, startupProbeBudget: 10)
    let k = FakeRemoteSourceHealthCheck(.KAVITA, startupProbeBudget: 10)
    let c = coordinator(g, k)
    try await withThrowingTaskGroup(of: Void.self) { group in
      for _ in 0..<10 { group.addTask { try await c.checkConfiguredSources() } }
      try await group.waitForAll()
    }
    #expect(g.callCount == 1)
    #expect(k.callCount == 1)
    #expect(c.currentStates().keys == [.GRIMMORY, .KAVITA])
  }
}
