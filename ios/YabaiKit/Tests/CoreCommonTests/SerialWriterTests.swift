import CoreCommon
import CoreModel
import Testing

struct SerialWriterTests {
  @Test func p1WritesWaitForCompletionAndContinueAfterFailure() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let writer = SerialWriter()
    let events = CurrentValueFlow<[String]>([])
    let first = writer.enqueue(on: scope) {
      events.update { $0.append("start") }
      try await Task.sleep(for: .milliseconds(30))
      events.update { $0.append("fail") }
      throw TestFailure.unsupported
    }
    let second = writer.enqueue(on: scope) { events.update { $0.append("next") } }
    await #expect(throws: TestFailure.unsupported) { try await first.value }
    try await second.value
    #expect(events.value == ["start", "fail", "next"])
  }

  @Test func p1CancellingOneWriteAllowsTheNextWrite() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let writer = SerialWriter()
    let started = CurrentValueFlow(false)
    let saved = CurrentValueFlow(false)
    let first = writer.enqueue(on: scope) {
      started.set(true)
      try await Task.sleep(for: .seconds(30))
    }
    let second = writer.enqueue(on: scope) { saved.set(true) }
    _ = try await firstValue(started) { $0 }
    first.cancel()
    await #expect(throws: CancellationError.self) { try await first.value }
    try await second.value
    #expect(saved.value)
  }

  @Test func p1ScopeCancellationStopsRunningAndQueuedWrites() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let writer = SerialWriter()
    let started = CurrentValueFlow(false)
    let saved = CurrentValueFlow(false)
    let release = AsyncStream<CheckedContinuation<Void, Never>>.makeStream()
    let running = writer.enqueue(on: scope) {
      // Hold the writer until the scope has finished cancelling every registered task.
      await withCheckedContinuation { continuation in
        release.continuation.yield(continuation)
        release.continuation.finish()
        started.set(true)
      }
      try Task.checkCancellation()
    }
    let queued = writer.enqueue(on: scope) { saved.set(true) }
    _ = try await firstValue(started) { $0 }
    scope.cancel()
    for await continuation in release.stream { continuation.resume() }
    await #expect(throws: CancellationError.self) { try await running.value }
    await #expect(throws: CancellationError.self) { try await queued.value }
    #expect(!saved.value)
  }
}
