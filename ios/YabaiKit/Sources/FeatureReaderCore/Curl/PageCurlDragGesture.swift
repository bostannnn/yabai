import CoreCommon
import Foundation
import Observation

@MainActor public protocol PageCurlDrag: AnyObject {
  var turn: PageCurlTurn { get }
  var grab: ReaderOffset { get }
  func awaitReady() async throws -> Bool
}
extension PageCurlDrag { public func awaitReady() async throws -> Bool { true } }

/// FIFO serialization shared by taps and drags, with cancellation-aware waiters.
@MainActor @Observable public final class PageCurlTapTurner {
  public var turnHandler: ((PageCurlTarget) async throws -> Bool)?
  public private(set) var isBusy = false
  @ObservationIgnored private var waiters: [(UUID, CheckedContinuation<Void, any Error>)] = []
  public init() {}
  public func withTurn<T>(_ block: @MainActor () async throws -> T) async throws -> T {
    try await acquire()
    defer { release() }
    try Task.checkCancellation()
    return try await block()
  }
  public func turn(target: PageCurlTarget) async throws -> Bool {
    try await withTurn { try await turnHandler?(target) ?? false }
  }
  private func acquire() async throws {
    try Task.checkCancellation()
    if !isBusy {
      isBusy = true
      return
    }
    let id = UUID()
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, any Error>) in
        waiters.append((id, c))
      }
    } onCancel: {
      Task { @MainActor in
        if let index = self.waiters.firstIndex(where: { $0.0 == id }) {
          self.waiters.remove(at: index).1.resume(throwing: CancellationError())
        }
      }
    }
  }
  private func release() {
    if waiters.isEmpty { isBusy = false } else { waiters.removeFirst().1.resume() }
  }
}
/// Pure pointer recognizer; request preparation is delegated so samples keep arriving while queued.
@MainActor public final class PageCurlDragGestureMachine {
  public var enabled: Bool
  public var rightToLeft: Bool
  public var yieldToLongPress: Bool
  public var isBusy: () -> Bool
  public var canStartTurn: (PageCurlTarget) -> Bool
  public var isSelectingText: () -> Bool
  public var onRequest: (PageCurlDragRequest) -> Void
  public var onCancelRequest: () -> Void
  public private(set) var request: PageCurlDragRequest?
  public private(set) var yielded = false
  private var down: ReaderPointerSample?
  private var startedBusy = false
  private var movedPastSlop = false
  private var velocity = ReaderPointerVelocity()
  public init(
    enabled: Bool = true, rightToLeft: Bool = false, yieldToLongPress: Bool = false,
    isBusy: @escaping () -> Bool = { false },
    canStartTurn: @escaping (PageCurlTarget) -> Bool = { _ in true },
    isSelectingText: @escaping () -> Bool = { false },
    onRequest: @escaping (PageCurlDragRequest) -> Void,
    onCancelRequest: @escaping () -> Void = {}
  ) {
    self.enabled = enabled
    self.rightToLeft = rightToLeft
    self.yieldToLongPress = yieldToLongPress
    self.isBusy = isBusy
    self.canStartTurn = canStartTurn
    self.isSelectingText = isSelectingText
    self.onRequest = onRequest
    self.onCancelRequest = onCancelRequest
  }
  public func cancel() {
    if let request, !request.sample.value.released { onCancelRequest() }
    down = nil
    request = nil
    yielded = true
  }
  @discardableResult public func receive(_ samples: [ReaderPointerSample]) -> Bool {
    guard let down else {
      guard let first = samples.first(where: \.pressed) else { return false }
      self.down = first
      startedBusy = enabled && isBusy()
      yielded = !enabled || isSelectingText()
      movedPastSlop = false
      request = nil
      velocity.reset()
      velocity.add(first)
      return startedBusy
    }
    let change = samples.first { $0.id == down.id }
    let cancelled = change?.consumed == true && request != nil
    if samples.filter(\.pressed).count > 1 || change == nil || cancelled {
      yielded = true
      if request != nil { onCancelRequest() }
    }
    if let change, !cancelled {
      velocity.add(change)
      let movement = change.position - down.position
      if request == nil && !yielded {
        if yieldToLongPress && !movedPastSlop && change.timeMillis - down.timeMillis > 500 {
          yielded = true
        }
        movedPastSlop = movedPastSlop || movement.getDistance() > 8
        if isSelectingText() { yielded = true }
        if abs(movement.y) > 8 && abs(movement.y) > abs(movement.x) * 1.5 { yielded = true }
        let target = resolvePageCurlTarget(
          horizontalDrag: movement.x, rightToLeft: rightToLeft, touchSlop: 8)
        if let target, !startedBusy && !canStartTurn(target) { yielded = true }
        if !yielded, let target {
          let input = PageCurlDragRequest(
            target: target, down: down.position,
            start: pageCurlDragStart(down: down.position, finger: change.position, touchSlop: 8),
            finger: change.position)
          request = input
          onRequest(input)
        }
      }
      request?.sample.set(
        .init(
          finger: change.position, released: !change.pressed,
          horizontalVelocity: change.pressed ? 0 : velocity.velocity().x))
    }
    let consumed = startedBusy || request != nil
    if samples.allSatisfy({ !$0.pressed }) {
      if let request, !request.sample.value.released { onCancelRequest() }
      self.down = nil
    }
    return consumed
  }
}
/// Own this controller for the gesture view's lifetime; the application supplies the task scope.
@MainActor public final class PageCurlDragController {
  public let state: PageCurlState
  public let turner: PageCurlTapTurner
  private let scope: TaskScope
  public var startTurn: (PageCurlTarget, ReaderOffset) async throws -> (any PageCurlDrag)?
  public var onTurnSettled: @MainActor (any PageCurlDrag, Bool) async throws -> Void
  public var onTurnEnded: @MainActor (any PageCurlDrag) -> Void
  private var jobs: [UUID: Task<Void, any Error>] = [:]
  private var activeID: UUID?
  public init(
    state: PageCurlState, gestureScope: TaskScope, turner: PageCurlTapTurner,
    startTurn: @escaping (PageCurlTarget, ReaderOffset) async throws -> (any PageCurlDrag)?,
    onTurnSettled: @escaping @MainActor (any PageCurlDrag, Bool) async throws -> Void,
    onTurnEnded: @escaping @MainActor (any PageCurlDrag) -> Void
  ) {
    self.state = state
    scope = gestureScope
    self.turner = turner
    self.startTurn = startTurn
    self.onTurnSettled = onTurnSettled
    self.onTurnEnded = onTurnEnded
  }
  public func submit(_ request: PageCurlDragRequest) {
    let id = UUID()
    activeID = id
    jobs[id] = scope.launch { [self] in try await run(request, id: id) }
  }
  private func run(_ request: PageCurlDragRequest, id: UUID) async throws {
    defer { jobs[id] = nil }
    try await turner.withTurn {
      let settle = onTurnSettled
      let end = onTurnEnded
      guard let drag = try await startTurn(request.target, request.down) else { return }
      try await drivePageCurlDrag(
        request: request, drag: drag, state: state, onSettled: settle, onEnded: end)
    }
  }
  public func cancelCurrent() { if let activeID { jobs[activeID]?.cancel() } }
  public func dispose() {
    let pending = Array(jobs.values)
    jobs.removeAll()
    pending.forEach { $0.cancel() }
  }
}
