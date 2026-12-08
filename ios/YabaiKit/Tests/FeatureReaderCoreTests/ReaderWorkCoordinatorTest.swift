import CoreModel
import Testing

@testable import FeatureReaderCore

struct ReaderWorkCoordinatorTest {
  @Test("background work waits for active reader lease and resumes immediately after close signal")
  func backgroundLease() async throws {
    let clock = ManualReaderClock()
    let coordinator = ReaderWorkCoordinator(
      openingGraceMillis: 0, backgroundRetryDelayMillis: 50, nowEpochMillis: { clock.now },
      sleep: { try await clock.sleep($0) })
    let lease = coordinator.beginReaderSession(itemId: "item-1")
    let done = CompletionFlag()
    let work = Task {
      try await coordinator.awaitBackgroundWorkAllowed()
      done.complete()
    }
    defer { work.cancel() }
    try await eventually { coordinator.waiterCount == 1 }
    #expect(!done.value)
    clock.advance(500)
    #expect(!done.value)
    #expect(clock.registrations == 0)
    lease.close()
    try await work.value
    #expect(done.value)
  }
  @Test("a reader visit runs from the first lease to the last") func visitLeases() {
    let clock = ManualReaderClock()
    clock.set(1_000)
    let c = ReaderWorkCoordinator(nowEpochMillis: { clock.now })
    let first = c.beginReaderSession(itemId: "item-1")
    clock.set(2_000)
    let second = c.beginReaderSession(itemId: "item-1")
    #expect(c.activeReaderItemIds.value == ["item-1"])
    #expect(c.readerVisitStartedAt(itemId: "item-1") == 1_000)
    #expect(c.readerVisitStartedAt(itemId: "item-2") == nil)
    first.close()
    #expect(c.readerVisitStartedAt(itemId: "item-1") == 1_000)
    second.close()
    #expect(c.activeReaderItemIds.value.isEmpty)
    #expect(c.readerVisitStartedAt(itemId: "item-1") == nil)
  }
  @Test("a reader back on the same book at once continues the visit") func resumeVisit() {
    let clock = ManualReaderClock()
    clock.set(1_000)
    let c = ReaderWorkCoordinator(nowEpochMillis: { clock.now })
    c.beginReaderSession(itemId: "item-1").close()
    clock.set(3_000)
    let recreated = c.beginReaderSession(itemId: "item-1")
    #expect(c.readerVisitStartedAt(itemId: "item-1") == 1_000)
    recreated.close()
    clock.set(60_000)
    _ = c.beginReaderSession(itemId: "item-1")
    #expect(c.readerVisitStartedAt(itemId: "item-1") == 60_000)
  }
  @Test("another book starts a new visit") func anotherBook() {
    let clock = ManualReaderClock()
    clock.set(1_000)
    let c = ReaderWorkCoordinator(nowEpochMillis: { clock.now })
    c.beginReaderSession(itemId: "item-1").close()
    clock.set(2_000)
    _ = c.beginReaderSession(itemId: "item-2")
    #expect(c.activeReaderItemIds.value == ["item-2"])
    #expect(c.readerVisitStartedAt(itemId: "item-2") == 2_000)
  }
  @Test("reader opening grace is time boxed") func grace() {
    let clock = ManualReaderClock()
    clock.set(1_000)
    let c = ReaderWorkCoordinator(
      openingGraceMillis: 250, backgroundRetryDelayMillis: 50, nowEpochMillis: { clock.now })
    c.notifyReaderOpening(itemId: "item-1")
    #expect(c.isReaderOpeningOrActive)
    clock.advance(251)
    #expect(!c.isReaderOpeningOrActive)
  }
  @Test("background work waits for opening grace deadline without polling active reader state")
  func graceDeadline() async throws {
    let clock = ManualReaderClock()
    let c = ReaderWorkCoordinator(
      openingGraceMillis: 250, backgroundRetryDelayMillis: 50, nowEpochMillis: { clock.now },
      sleep: { try await clock.sleep($0) })
    c.notifyReaderOpening(itemId: "item-1")
    let done = CompletionFlag()
    let work = Task { try await c.awaitBackgroundWorkAllowed() }
    defer { work.cancel() }
    let completion = Task {
      try await work.value
      done.complete()
    }
    try await eventually { clock.pending == 1 && c.waiterCount == 1 }
    #expect(!done.value)
    clock.advance(249)
    #expect(!done.value)
    #expect(clock.registrations == 1)
    clock.advance(1)
    try await completion.value
    #expect(done.value)
    #expect(clock.pending == 0)
    #expect(c.waiterCount == 0)
  }
  @Test(
    "best effort reader work waits for visible page load and resumes immediately after close signal"
  ) func visibleLoad() async throws {
    let clock = ManualReaderClock()
    let finish = ReaderWorkSignal()
    let c = ReaderWorkCoordinator(
      openingGraceMillis: 0, backgroundRetryDelayMillis: 50, nowEpochMillis: { clock.now },
      sleep: { try await clock.sleep($0) })
    let load = Task { try await c.runVisiblePageLoad(itemId: "item-1") { try await finish.wait() } }
    defer { load.cancel() }
    try await eventually { finish.waiterCount == 1 }
    let done = CompletionFlag()
    let best = Task {
      try await c.awaitReaderBestEffortWorkAllowed()
      done.complete()
    }
    defer { best.cancel() }
    try await eventually { c.waiterCount == 1 }
    #expect(c.hasVisiblePageLoads)
    #expect(!done.value)
    clock.advance(500)
    #expect(!done.value)
    finish.complete()
    try await load.value
    try await best.value
    #expect(!c.hasVisiblePageLoads)
    #expect(done.value)
  }
  @Test func cancellationRemovesAllWaitersAndSleepers() async throws {
    let clock = ManualReaderClock()
    let c = ReaderWorkCoordinator(
      openingGraceMillis: 250, nowEpochMillis: { clock.now }, sleep: { try await clock.sleep($0) })
    c.notifyReaderOpening(itemId: "item-1")
    let work = Task { try await c.awaitBackgroundWorkAllowed() }
    try await eventually { c.waiterCount == 1 && clock.pending == 1 }
    work.cancel()
    await #expect(throws: CancellationError.self) { try await work.value }
    #expect(c.waiterCount == 0)
    #expect(clock.pending == 0)
    let lease = c.beginReaderSession(itemId: "item-1")
    let active = Task { try await c.awaitBackgroundWorkAllowed() }
    try await eventually { c.waiterCount == 1 }
    active.cancel()
    await #expect(throws: CancellationError.self) { try await active.value }
    #expect(c.waiterCount == 0)
    lease.close()
  }
  @Test func cancelledVisibleLoadReleasesLeaseAndBestEffortWaitCanCancel() async throws {
    let c = ReaderWorkCoordinator()
    let gate = ReaderWorkSignal()
    let load = Task { try await c.runVisiblePageLoad(itemId: "book") { try await gate.wait() } }
    try await eventually { gate.waiterCount == 1 }
    let best = Task { try await c.awaitReaderBestEffortWorkAllowed() }
    try await eventually { c.waiterCount == 1 }
    best.cancel()
    await #expect(throws: CancellationError.self) { try await best.value }
    #expect(c.waiterCount == 0)
    load.cancel()
    await #expect(throws: CancellationError.self) { try await load.value }
    #expect(!c.hasVisiblePageLoads)
  }
  @Test func signalBroadcastAndCancellationBeforeRegistration() async throws {
    let signal = ReaderWorkSignal()
    let tasks = (0..<10).map { _ in Task { try await signal.wait() } }
    try await eventually { signal.waiterCount == 10 }
    signal.complete()
    signal.complete()
    for task in tasks { try await task.value }
    #expect(signal.waiterCount == 0)
    for _ in 0..<50 {
      let task = Task { try await signal.wait() }
      task.cancel()
      // A task which already finished before cancellation may validly succeed.
      _ = await task.result
    }
    #expect(signal.waiterCount == 0)
  }
  @Test func graceExtensionAndActiveLeaseWakeWithoutPolling() async throws {
    let clock = ManualReaderClock()
    let c = ReaderWorkCoordinator(
      openingGraceMillis: 250, nowEpochMillis: { clock.now }, sleep: { try await clock.sleep($0) })
    c.notifyReaderOpening(itemId: "book")
    let done = CompletionFlag()
    let task = Task {
      try await c.awaitBackgroundWorkAllowed()
      done.complete()
    }
    defer { task.cancel() }
    try await eventually { clock.pending == 1 && c.waiterCount == 1 }
    clock.advance(100)
    let lease = c.beginReaderSession(itemId: "book")
    try await eventually { clock.pending == 0 && c.waiterCount == 1 }
    clock.advance(250)
    #expect(!done.value)
    lease.close()
    try await task.value
    #expect(done.value)
    #expect(clock.pending == 0)
    #expect(c.waiterCount == 0)
  }
  @Test func leasesCloseOnceAndKeysAreLiteral() {
    let c = ReaderWorkCoordinator(openingGraceMillis: 0)
    let a = c.beginReaderSession(itemId: "é")
    let b = c.beginReaderSession(itemId: "e\u{301}")
    #expect(c.activeReaderItemIds.value.count == 2)
    a.close()
    a.close()
    #expect(c.activeReaderItemIds.value.keysForTest == ["e\u{301}"].map(textKey))
    b.close()
    #expect(c.activeReaderItemIds.value.isEmpty)
  }
}
extension ModelStringSet { fileprivate var keysForTest: [[UInt16]] { map(textKey) } }
