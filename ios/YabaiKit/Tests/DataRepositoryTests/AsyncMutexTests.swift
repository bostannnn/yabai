@testable import DataRepository
import Testing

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
}
