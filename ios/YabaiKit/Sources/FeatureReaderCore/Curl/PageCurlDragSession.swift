import CoreModel
import Foundation

public struct PageCurlDragSample: Hashable, Sendable {
  public var finger: ReaderOffset
  public var released: Bool
  public var horizontalVelocity: Float
  public init(finger: ReaderOffset, released: Bool = false, horizontalVelocity: Float = 0) {
    self.finger = finger
    self.released = released
    self.horizontalVelocity = horizontalVelocity
  }
}
public final class PageCurlDragRequest: Sendable {
  public let target: PageCurlTarget
  public let down: ReaderOffset
  public let start: ReaderOffset
  public let sample: CurrentValueFlow<PageCurlDragSample>
  public init(target: PageCurlTarget, down: ReaderOffset, start: ReaderOffset, finger: ReaderOffset)
  {
    self.target = target
    self.down = down
    self.start = start
    sample = .init(.init(finger: finger))
  }
}
public func pageCurlDragStart(down: ReaderOffset, finger: ReaderOffset, touchSlop: Float)
  -> ReaderOffset
{
  let delta = finger - down
  if abs(delta.x) <= touchSlop { return finger }
  return down + delta * (touchSlop / abs(delta.x))
}
@MainActor public func drivePageCurlDrag(
  request: PageCurlDragRequest, drag: any PageCurlDrag, state: PageCurlState,
  onSettled: @escaping @MainActor (any PageCurlDrag, Bool) async throws -> Void,
  onEnded: @escaping @MainActor (any PageCurlDrag) -> Void
) async throws {
  var settled = false
  var failure: (any Error)?
  do {
    if try await drag.awaitReady() {
      try Task.checkCancellation()
      let turn = drag.turn
      let releasedBeforeReady = request.sample.value.released
      var release: PageCurlDragSample?
      for try await sample in request.sample {
        try Task.checkCancellation()
        state.snapTo(
          turn.edgeForFinger(grab: drag.grab, start: request.start, finger: sample.finger))
        if sample.released {
          release = sample
          break
        }
      }
      try Task.checkCancellation()
      if let release, let edge = state.edge {
        let commit = shouldCommitPageCurl(
          progress: turn.commitProgress(grab: drag.grab, edge: edge),
          velocity: turn.commitVelocity(horizontalVelocity: release.horizontalVelocity))
        if releasedBeforeReady {
          state.snapTo(turn.restingEdge(grab: drag.grab))
          if commit {
            try await state.animateAlong(durationMillis: PageCurlTapTurnDurationMillis) {
              turn.automaticTurnEdge(grab: drag.grab, fraction: $0)
            }
          }
        } else {
          let target =
            commit ? turn.committedEdge(grab: drag.grab) : turn.restingEdge(grab: drag.grab)
          try await state.animateTo(
            target: target, durationMillis: turn.settleDurationMillis(from: edge, to: target))
        }
        try Task.checkCancellation()
        try await onSettled(drag, commit)
        settled = true
      }
    }
  } catch { failure = error }
  // Kotlin NonCancellable: bounded cleanup is awaited before the turn lock is released.
  let needsRestore = !settled
  let cleanup = Task { @MainActor in
    defer {
      onEnded(drag)
      state.reset()
    }
    if needsRestore { try await onSettled(drag, false) }
  }
  do { try await cleanup.value } catch { failure = error }
  if let failure { throw failure }
  try Task.checkCancellation()
}
