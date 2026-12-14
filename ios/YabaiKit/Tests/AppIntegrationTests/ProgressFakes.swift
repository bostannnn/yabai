import CoreModel
import DataRepository
import Foundation
import Testing

struct TestFailure: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

// Only the failure deadline uses real time. Success always requires the requested observation.
@MainActor func waitForUiState(
  sourceLocation: SourceLocation = #_sourceLocation, _ ready: () -> Bool
) async throws {
  let deadline = ContinuousClock.now + .seconds(10)
  while !ready() {
    try Task.checkCancellation()
    try #require(ContinuousClock.now < deadline, "Timed out waiting for AppViewModel state", sourceLocation: sourceLocation)
    await Task.yield()
  }
}

struct TestGate: Sendable {
  private let opened = CurrentValueFlow(false)
  func open() { opened.set(true) }
  func wait() async throws {
    for try await value in opened {
      try Task.checkCancellation()
      if value { return }
    }
    throw CancellationError()
  }
}

// The owner's action APIs return Void. TaskScope inherits task-local values, so this
// marker is released when the work launched by that action has actually returned.
final class SelectionCompletion: Sendable {
  @TaskLocal static var marker: SelectionCompletion?
  let finished: CurrentValueFlow<Bool>
  init(_ finished: CurrentValueFlow<Bool>) { self.finished = finished }
  deinit { finished.set(true) }
  @MainActor static func track(_ action: () throws -> Void) rethrows -> CurrentValueFlow<Bool> {
    let signal = CurrentValueFlow(false)
    try $marker.withValue(SelectionCompletion(signal), operation: action)
    return signal
  }
}

final class TestClock: Sendable {
  // Swift can register a replacement debounce after the previous timer was released.
  // Keep the virtual interval open until the corresponding publication has arrived.
  private let time = CurrentValueFlow<Int64>(1_700_000_000_000)
  private let horizon = CurrentValueFlow<Int64>(1_700_000_000_000)
  private let waits = CurrentValueFlow<[Int64]>([])
  func now() -> Int64 { time.value }
  func isWaiting(_ delay: Int64) -> Bool { waits.value.contains(delay) }

  @MainActor func advance(
    _ millis: Int64, sourceLocation: SourceLocation = #_sourceLocation, until published: () -> Bool
  ) async throws {
    let end = now() + millis
    horizon.set(end)
    try await waitForUiState(sourceLocation: sourceLocation, published)
    time.set(end)
  }

  func sleep(_ delay: Int64) async throws {
    let due = now() + delay
    waits.update { $0.append(delay) }
    defer {
      waits.update { values in
        if let index = values.firstIndex(of: delay) { values.remove(at: index) }
      }
    }
    for try await instant in horizon {
      try Task.checkCancellation()
      if instant >= due { return }
    }
    throw CancellationError()
  }
}

final class BlockingSourceProgressSync: SourceProgressSync {
  let sourceType: SourceType
  private let completionGate = TestGate()
  private let pulls = CurrentValueFlow(0)
  private let pushes = CurrentValueFlow(0)
  init(sourceType: SourceType) { self.sourceType = sourceType }
  var syncItemCalls: Int { pulls.value }
  var pushPendingProgressCalls: Int { pushes.value }
  func syncItem(item: ReadableItem) async throws {
    pulls.update { $0 += 1 }
    try await completionGate.wait()
  }
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] {
    pushes.update { $0 += 1 }
    return []
  }
  func allowCompletion() { completionGate.open() }
}

final class BlockingFailingSourceProgressSync: SourceProgressSync {
  let sourceType: SourceType
  private let throwable: any Error
  private let failureGate = TestGate()
  private let pulls = CurrentValueFlow(0)
  init(sourceType: SourceType, throwable: any Error = TestFailure("Sync unavailable")) {
    self.sourceType = sourceType
    self.throwable = throwable
  }
  var syncItemCalls: Int { pulls.value }
  func syncItem(item: ReadableItem) async throws {
    pulls.update { $0 += 1 }
    try await failureGate.wait()
    throw throwable
  }
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] { [] }
  func allowFailure() { failureGate.open() }
}

struct FailingSourceProgressSync: SourceProgressSync {
  let sourceType: SourceType
  func syncItem(item: ReadableItem) async throws { throw TestFailure("Sync unavailable") }
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] { [] }
}

struct NetworkFailingSourceProgressSync: SourceProgressSync {
  let sourceType: SourceType
  func syncItem(item: ReadableItem) async throws {
    throw URLError(.notConnectedToInternet, userInfo: [NSLocalizedDescriptionKey: "Network unavailable"])
  }
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] { [] }
}

final class RetryablePendingSourceProgressSync: SourceProgressSync {
  let sourceType: SourceType
  private let firstFailure: any Error
  private let pushes = CurrentValueFlow(0)
  init(sourceType: SourceType, firstFailure: any Error) {
    self.sourceType = sourceType
    self.firstFailure = firstFailure
  }
  var pushPendingProgressCalls: Int { pushes.value }
  func syncItem(item: ReadableItem) async throws {}
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] {
    var first = false
    pushes.update { $0 += 1; first = $0 == 1 }
    return first ? [.init(sourceType: sourceType, throwable: firstFailure)] : []
  }
}

final class FailingPendingSourceProgressSync: SourceProgressSync {
  let sourceType: SourceType
  private let throwable: any Error
  private let pushes = CurrentValueFlow(0)
  init(sourceType: SourceType, throwable: any Error = TestFailure("Sync unavailable")) {
    self.sourceType = sourceType
    self.throwable = throwable
  }
  var pushPendingProgressCalls: Int { pushes.value }
  func syncItem(item: ReadableItem) async throws {}
  func pushPendingProgress(items: [ReadableItem]) async throws -> [SourceProgressSyncFailure] {
    pushes.update { $0 += 1 }
    return [.init(sourceType: sourceType, throwable: throwable)]
  }
}
