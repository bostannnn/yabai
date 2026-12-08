import CoreModel
import Testing

@testable import FeatureReaderCore

@MainActor private final class SessionTestDrag: PageCurlDrag {
  let turn: PageCurlTurn
  let grab: ReaderOffset
  let ready = ReaderWorkSignal()
  var result = true
  init() throws {
    turn = try #require(
      buildPageCurlTurn(
        target: .Next, paperBounds: .init(left: 0, top: 0, right: 500, bottom: 600),
        bookBounds: .init(left: 0, top: 0, right: 500, bottom: 600), outward: 1, follow: .Edge,
        backIsFacingPage: false))
    grab = try turn.grabPoint(touchY: 300)
  }
  func awaitReady() async throws -> Bool {
    try await ready.wait()
    return result
  }
}
private func dragRequest() -> PageCurlDragRequest {
  .init(
    target: .Next, down: .init(x: 490, y: 300), start: .init(x: 480, y: 300),
    finger: .init(x: 450, y: 300))
}
@MainActor private func finishAnimation(
  _ clock: ManualReaderClock, done: @escaping @MainActor @Sendable () -> Bool
) async throws {
  for _ in 0..<40 {
    if done() { return }
    try await eventually {
      let finished = await done()
      return clock.pending > 0 || finished
    }
    if done() { return }
    clock.advance(16)
    await Task.yield()
  }
  try await eventually { await done() }
}
@MainActor private final class SessionResult {
  var committed: Bool?
  var ended = false
  var events: [String] = []
}
@MainActor struct PageCurlDragSessionTest {
  @Test("first drag sample preserves movement beyond slop in both directions") func slop() {
    #expect(
      pageCurlDragStart(down: .init(x: 500, y: 200), finger: .init(x: 400, y: 220), touchSlop: 20)
        == .init(x: 480, y: 204))
    #expect(
      pageCurlDragStart(down: .init(x: 100, y: 200), finger: .init(x: 200, y: 180), touchSlop: 20)
        == .init(x: 120, y: 196))
  }
  @Test("flick released before images load gets a visible animation before commit")
  func releasedBeforeReady() async throws {
    let drag = try SessionTestDrag()
    let input = dragRequest()
    let clock = ManualReaderClock()
    let state = PageCurlState(frameClock: clock)
    let result = SessionResult()
    let task = Task {
      try await drivePageCurlDrag(
        request: input, drag: drag, state: state,
        onSettled: { _, committed in result.committed = committed },
        onEnded: { _ in result.ended = true })
    }
    input.sample.set(.init(finger: .init(x: 60, y: 300), released: true, horizontalVelocity: -1200))
    clock.advance(600)
    await Task.yield()
    #expect(result.committed == nil && !result.ended)
    drag.ready.complete()
    try await eventually { clock.pending > 0 }
    clock.advance(16)
    try await eventually { clock.pending > 0 }
    clock.advance(100)
    try await eventually { (await state.edge?.x ?? 500) < 500 }
    #expect(result.committed == nil)
    try await finishAnimation(clock) { result.ended }
    try await task.value
    #expect(result.committed == true && result.ended)
  }
  @Test("a held drag catches up to latest finger and follows subsequent movement") func held()
    async throws
  {
    let drag = try SessionTestDrag()
    let input = dragRequest()
    let clock = ManualReaderClock()
    let state = PageCurlState(frameClock: clock)
    let result = SessionResult()
    let task = Task {
      try await drivePageCurlDrag(
        request: input, drag: drag, state: state,
        onSettled: { _, committed in result.committed = committed },
        onEnded: { _ in result.ended = true })
    }
    input.sample.set(.init(finger: .init(x: 300, y: 320)))
    drag.ready.complete()
    let first = drag.turn.edgeForFinger(
      grab: drag.grab, start: input.start, finger: .init(x: 300, y: 320))
    try await eventually { await state.edge == first }
    input.sample.set(.init(finger: .init(x: 230, y: 340)))
    let next = drag.turn.edgeForFinger(
      grab: drag.grab, start: input.start, finger: .init(x: 230, y: 340))
    try await eventually { await state.edge == next }
    input.sample.set(.init(finger: input.start, released: true))
    try await finishAnimation(clock) { result.ended }
    try await task.value
    #expect(result.committed == false)
  }
  @Test("cancel during preparation restores the navigator before removing the overlay")
  func cancelPreparation() async throws {
    let drag = try SessionTestDrag()
    let state = PageCurlState()
    let result = SessionResult()
    let task = Task {
      try await drivePageCurlDrag(
        request: dragRequest(), drag: drag, state: state,
        onSettled: { _, committed in
          #expect(!committed)
          try await Task.sleep(for: .milliseconds(50))
          result.events.append("restored")
        }, onEnded: { _ in result.events.append("ended") })
    }
    await Task.yield()
    task.cancel()
    do {
      try await task.value
      Issue.record("Expected cancellation")
    } catch is CancellationError {} catch { throw error }
    #expect(result.events == ["restored", "ended"])
    #expect(state.edge == nil)
  }
  @Test("failed preparation cannot commit a page") func failedPreparation() async throws {
    let drag = try SessionTestDrag()
    drag.result = false
    drag.ready.complete()
    var results: [Bool] = []
    try await drivePageCurlDrag(
      request: dragRequest(), drag: drag, state: PageCurlState(),
      onSettled: { _, committed in results.append(committed) }, onEnded: { _ in })
    #expect(results == [false])
  }
  @Test("Added: turner serializes taps and drags and removes a cancelled waiter")
  func serialization() async throws {
    let turner = PageCurlTapTurner()
    let gate = ReaderWorkSignal()
    let result = SessionResult()
    let first = Task {
      try await turner.withTurn {
        result.events.append("first")
        try await gate.wait()
      }
    }
    try await eventually { await turner.isBusy }
    let cancelled = Task { try await turner.withTurn { result.events.append("cancelled") } }
    await Task.yield()
    cancelled.cancel()
    do {
      try await cancelled.value
      Issue.record("Expected cancellation")
    } catch is CancellationError {} catch { throw error }
    let next = Task { try await turner.withTurn { result.events.append("next") } }
    gate.complete()
    try await first.value
    try await next.value
    #expect(result.events == ["first", "next"])
    #expect(!turner.isBusy)
  }
}
