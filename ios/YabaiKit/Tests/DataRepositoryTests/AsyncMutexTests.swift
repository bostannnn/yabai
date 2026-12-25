import Foundation
import Testing

@testable import DataRepository

struct AsyncMutexTests {
  private func waitForQueue(_ mutex: AsyncMutex, count: Int) async throws {
    for _ in 0..<100_000 {
      if mutex.queuedWaiterCount == count { return }
      await Task.yield()
    }
    throw TestError("Mutex queue did not reach \(count)")
  }
  @Test func fifoWaitersAndCancelledWaiterLeavesQueue() async throws {
    let mutex = AsyncMutex()
    let order = Recorder<[Int]>([])
    try await mutex.lock()
    let one = Task { try await mutex.withLock { order.update { $0.append(1) } } }
    try await waitForQueue(mutex, count: 1)
    let cancelled = Task { try await mutex.withLock { order.update { $0.append(2) } } }
    try await waitForQueue(mutex, count: 2)
    let three = Task { try await mutex.withLock { order.update { $0.append(3) } } }
    try await waitForQueue(mutex, count: 3)
    cancelled.cancel()
    await #expect(throws: CancellationError.self) { try await cancelled.value }
    #expect(mutex.queuedWaiterCount == 2)
    mutex.unlock()
    try await one.value
    try await three.value
    #expect(order.value == [1, 3])
    #expect(mutex.queuedWaiterCount == 0)
    #expect(try await mutex.withLock { 42 } == 42)
  }
  @Test func cancelledBeforeLockAndThrownBodyDoNotLeakPermit() async throws {
    let mutex = AsyncMutex()
    let release = AccessGate()
    let task = Task {
      await release.wait()
      try await mutex.withLock { _ = Issue.record("Cancelled task acquired lock") }
    }
    task.cancel()
    await release.open()
    await #expect(throws: CancellationError.self) { try await task.value }
    await #expect(throws: TestError("body")) {
      try await mutex.withLock { throw TestError("body") }
    }
    #expect(try await mutex.withLock { 7 } == 7)
  }
  @Test func cancellationRacingHandoffDoesNotLosePermit() async throws {
    let mutex = AsyncMutex()
    for _ in 0..<100 {
      try await mutex.lock()
      let task = Task { try await mutex.withLock { 1 } }
      try await waitForQueue(mutex, count: 1)
      mutex.unlock()
      task.cancel()
      do { _ = try await task.value } catch is CancellationError {} catch { throw error }
      #expect(try await mutex.withLock { 2 } == 2)
    }
  }
  /// Runs both on threads of their own at the same moment. False when they are still busy after ten seconds.
  private func finishAtOnce(_ actions: [@Sendable () -> Void]) -> Bool {
    let arrived = Recorder(0)
    let done = DispatchSemaphore(value: 0)
    for action in actions {
      Thread.detachNewThread {
        arrived.update { $0 += 1 }
        while arrived.value < actions.count {}
        action()
        done.signal()
      }
    }
    return actions.allSatisfy { _ in done.wait(timeout: .now() + 10) == .success }
  }
  /// Cancelling holds the task while it asks the mutex to forget it, so the mutex must not wake a task from inside
  /// its own lock. It did, and a page of covers that closed at the wrong moment froze the app for good.
  @Test func cancellingAndHandingOffAtOnceDoNotWaitForEachOther() async throws {
    let mutex = AsyncMutex()
    for _ in 0..<5_000 {
      try await mutex.lock()
      let task = Task { try await mutex.withLock {} }
      try await waitForQueue(mutex, count: 1)
      try #require(finishAtOnce([{ mutex.unlock() }, { task.cancel() }]))
      _ = await task.result
    }
    #expect(try await mutex.withLock { 3 } == 3)
  }
}
