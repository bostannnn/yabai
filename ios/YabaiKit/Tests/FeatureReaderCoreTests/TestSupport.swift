import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureReaderCore

func expectNear(
  _ actual: Float, _ expected: Float, _ tolerance: Float = 0.001,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  #expect(abs(actual - expected) <= tolerance, sourceLocation: sourceLocation)
}
func expectOffset(
  _ actual: ReaderOffset, _ expected: ReaderOffset,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  expectNear(actual.x, expected.x, sourceLocation: sourceLocation)
  expectNear(actual.y, expected.y, sourceLocation: sourceLocation)
}
func squareLayout(_ edge: Int) -> ReaderZoomLayout {
  .init(
    viewportSize: .init(width: edge, height: edge),
    contentSize: .init(width: Float(edge), height: Float(edge)))
}
func testBook(_ source: SourceType = .KAVITA) -> ReadableItem {
  .init(
    id: source == .LOCAL ? "local:1" : "kavita:item:1", sourceType: source,
    libraryId: "kavita:library:1",
    title: "The Lantern Keepers", format: .EPUB)
}
final class ManualReaderClock: Sendable, ReaderFrameClock {
  private struct Sleeper {
    let deadline: Int64
    let signal: ReaderWorkSignal
  }
  private struct State {
    var now: Int64 = 0
    var sleepers: [UUID: Sleeper] = [:]
    var registrations = 0
  }
  private let state = Mutex(State())
  var now: Int64 { state.withLock { $0.now } }
  var pending: Int { state.withLock { $0.sleepers.count } }
  var registrations: Int { state.withLock { $0.registrations } }
  func set(_ now: Int64) { state.withLock { $0.now = now } }
  func advance(_ millis: Int64) {
    let signals = state.withLock { state in
      state.now += millis
      let due = state.sleepers.filter { $0.value.deadline <= state.now }
      for id in due.keys { state.sleepers[id] = nil }
      return due.values.map(\.signal)
    }
    for signal in signals { signal.complete() }
  }
  func sleep(_ milliseconds: Int64) async throws {
    try Task.checkCancellation()
    if milliseconds <= 0 { return }
    let id = UUID()
    let signal = ReaderWorkSignal()
    state.withLock {
      $0.sleepers[id] = Sleeper(deadline: $0.now + milliseconds, signal: signal)
      $0.registrations += 1
    }
    defer { _ = state.withLock { $0.sleepers.removeValue(forKey: id) } }
    try await signal.wait()
  }
  func nextFrameNanos() async throws -> Int64 {
    try await sleep(16)
    return now * 1_000_000
  }
}
struct TestWaitTimeout: Error {}
func eventually(_ predicate: @escaping @Sendable () async -> Bool) async throws {
  let deadline = ContinuousClock.now.advanced(by: .seconds(5))
  while !(await predicate()) {
    if ContinuousClock.now >= deadline { throw TestWaitTimeout() }
    await Task.yield()
  }
}
final class CompletionFlag: Sendable {
  private let state = Mutex(false)
  var value: Bool { state.withLock { $0 } }
  func complete() { state.withLock { $0 = true } }
}
