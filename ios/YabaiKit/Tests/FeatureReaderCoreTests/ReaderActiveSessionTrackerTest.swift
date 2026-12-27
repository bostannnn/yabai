import CoreCommon
import CoreModel
import Foundation
import Synchronization
import Testing

@testable import FeatureReaderCore

@MainActor struct ReaderActiveSessionTrackerTest {
  @Test func startIsIdempotentFlushResetsAndUsesItemPageCount() async throws {
    let clock = ManualReaderClock()
    let recorder = SessionRecorder()
    let scope = TaskScope()
    defer { scope.cancel() }
    let item = testBook().copy { $0.pageCount = 99 }
    let tracker = ReaderActiveSessionTracker(
      item: item, recorder: recorder, scope: scope, nowEpochMillis: { clock.now })
    tracker.flushAndReset(page: 1, percent: 0.1, pageCount: nil)
    tracker.start(page: 1, percent: 0.1)
    clock.advance(10)
    tracker.start(page: 2, percent: 0.2)
    clock.advance(10)
    tracker.flushAndReset(page: 4, percent: 0.4, pageCount: nil)
    tracker.flushAndReset(page: 5, percent: 0.5, pageCount: 5)
    try await eventually { recorder.inputs.withLock { $0.count } == 1 }
    let input = try #require(recorder.inputs.withLock { $0.first })
    #expect(input.startedAtEpochMillis == 0)
    #expect(input.endedAtEpochMillis == 20)
    #expect(input.pageCount == 99)
    #expect(input.toPage == 4)
    #expect(input.toPercent == 0.4)
    #expect(input.fromPage == 1)
    #expect(input.fromPercent == 0.1)
  }

  @Test func catchingAClosingBookStartsASecondSessionWithoutCountingTheClosingTime() async throws {
    let clock = ManualReaderClock(), recorder = SessionRecorder(), scope = TaskScope()
    defer { scope.cancel() }
    let tracker = ReaderActiveSessionTracker(
      item: testBook(), recorder: recorder, scope: scope, nowEpochMillis: { clock.now })
    clock.set(100)
    tracker.start(page: 1, percent: 0.1)
    clock.set(200)
    tracker.flushAndReset(page: 2, percent: 0.2, pageCount: 10)
    clock.set(250)
    tracker.start(page: 2, percent: 0.2)
    clock.set(400)
    tracker.flushAndReset(page: 3, percent: 0.3, pageCount: 10)
    tracker.flushAndReset(page: 3, percent: 0.3, pageCount: 10)
    try await eventually { recorder.inputs.withLock { $0.count } == 2 }
    let saved = recorder.inputs.withLock { $0 }.sorted { $0.startedAtEpochMillis < $1.startedAtEpochMillis }
    #expect(saved.map(\.startedAtEpochMillis) == [100, 250])
    #expect(saved.map(\.endedAtEpochMillis) == [200, 400])
    #expect(saved.map(\.fromPage) == [1, 2])
    #expect(saved.map(\.toPage) == [2, 3])
    #expect(saved.map(\.fromPercent) == [0.1, 0.2])
  }

  @Test func nonpositiveDurationDoesNotRecordAndCancelledScopeDoesNotRecord() async throws {
    let clock = ManualReaderClock()
    let recorder = SessionRecorder()
    let scope = TaskScope()
    let tracker = ReaderActiveSessionTracker(
      item: testBook(), recorder: recorder, scope: scope, nowEpochMillis: { clock.now })
    tracker.start(page: nil, percent: nil)
    tracker.flushAndReset(page: nil, percent: nil, pageCount: nil)
    clock.set(5)
    tracker.start(page: 2, percent: nil)
    clock.set(4)
    tracker.flushAndReset(page: 3, percent: nil, pageCount: nil)
    #expect(recorder.inputs.withLock { $0.isEmpty })
    scope.cancel()
    tracker.start(page: nil, percent: nil)
    clock.advance(10)
    tracker.flushAndReset(page: nil, percent: nil, pageCount: 30)
    // A barrier on the same actor allows the launched operation to make its cancellation check.
    for _ in 0..<20 { await Task.yield() }
    #expect(recorder.inputs.withLock { $0.isEmpty })
  }
}
private final class SessionRecorder: JournalReadingSessionRecorder {
  let inputs = Mutex<[JournalReadingSessionInput]>([])
  func recordReadingSession(input: JournalReadingSessionInput) async throws {
    inputs.withLock { $0.append(input) }
  }
}
