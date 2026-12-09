import CoreModel
import Foundation
import Synchronization

/// A one-shot broadcast. Each waiter owns its cancellation state, including cancellation before registration.
final class ReaderWorkSignal: Sendable {
  private struct State {
    var completed = false
    var waiters: [UUID: Waiter] = [:]
  }
  private final class Waiter: Sendable {
    private struct State {
      var result: Result<Void, any Error>?
      var continuation: CheckedContinuation<Void, any Error>?
    }
    private let state = Mutex(State())
    func install(_ continuation: CheckedContinuation<Void, any Error>) {
      let result = state.withLock { state -> Result<Void, any Error>? in
        if let result = state.result { return result }
        state.continuation = continuation
        return nil
      }
      if let result { continuation.resume(with: result) }
    }
    func finish(_ result: Result<Void, any Error>) {
      let continuation = state.withLock { state in
        guard state.result == nil else {
          return Optional<CheckedContinuation<Void, any Error>>.none
        }
        state.result = result
        let continuation = state.continuation
        state.continuation = nil
        return continuation
      }
      continuation?.resume(with: result)
    }
  }
  private let state = Mutex(State())
  var waiterCount: Int { state.withLock { $0.waiters.count } }
  func complete() {
    let waiters = state.withLock { state in
      state.completed = true
      let values = Array(state.waiters.values)
      state.waiters.removeAll()
      return values
    }
    for waiter in waiters { waiter.finish(.success(())) }
  }
  func wait() async throws {
    let id = UUID()
    let waiter = Waiter()
    try await withTaskCancellationHandler {
      try Task.checkCancellation()
      let completed = state.withLock { state in
        if state.completed { return true }
        state.waiters[id] = waiter
        return false
      }
      defer { _ = state.withLock { $0.waiters.removeValue(forKey: id) } }
      if completed { waiter.finish(.success(())) }
      try await withCheckedThrowingContinuation { waiter.install($0) }
      try Task.checkCancellation()
    } onCancel: {
      _ = self.state.withLock { $0.waiters.removeValue(forKey: id) }
      waiter.finish(.failure(CancellationError()))
    }
  }
}
public final class ReaderWorkCoordinator: Sendable {
  private struct EndedVisit {
    var itemId: String
    var started: Int64
    var ended: Int64
  }
  private struct State {
    var active: ModelStringMap<Int> = [:]
    var visible: ModelStringMap<Int> = [:]
    var visits: ModelStringMap<Int64> = [:]
    var lastEnded: EndedVisit?
    var openingUntil: Int64 = 0
    var signal = ReaderWorkSignal()
    var publications: [ModelStringSet] = []
    var publishing = false
    mutating func changed() -> ReaderWorkSignal {
      let old = signal
      signal = ReaderWorkSignal()
      return old
    }
  }
  private let state = Mutex(State())
  private let openingGraceMillis: Int64
  private let nowEpochMillis: @Sendable () -> Int64
  private let sleep: @Sendable (Int64) async throws -> Void
  public let activeReaderItemIds = CurrentValueFlow<ModelStringSet>([])
  public init(
    openingGraceMillis: Int64 = 2_500, backgroundRetryDelayMillis: Int64 = 120,
    nowEpochMillis: @escaping @Sendable () -> Int64 = { currentEpochMillis() },
    sleep: @escaping @Sendable (Int64) async throws -> Void = {
      try await Task.sleep(for: .milliseconds($0))
    }
  ) {
    self.openingGraceMillis = openingGraceMillis
    self.nowEpochMillis = nowEpochMillis
    self.sleep = sleep
  }
  public var isReaderOpeningOrActive: Bool {
    state.withLock { !$0.active.isEmpty || nowEpochMillis() < $0.openingUntil }
  }
  public var hasVisiblePageLoads: Bool { state.withLock { !$0.visible.isEmpty } }
  public var isReaderBestEffortWorkAllowed: Bool { !hasVisiblePageLoads }
  public func readerVisitStartedAt(itemId: String) -> Int64? {
    state.withLock { $0.visits[itemId] }
  }
  public func notifyReaderOpening(itemId: String) {
    let signal = state.withLock { state -> ReaderWorkSignal? in
      let next = max(state.openingUntil, nowEpochMillis() &+ openingGraceMillis)
      if next == state.openingUntil { return nil }
      state.openingUntil = next
      return state.changed()
    }
    signal?.complete()
  }
  public func beginReaderSession(itemId: String) -> ReaderWorkLease {
    let signal = state.withLock { state in
      let now = nowEpochMillis()
      state.openingUntil = max(state.openingUntil, now &+ openingGraceMillis)
      state.active[itemId] = (state.active[itemId] ?? 0) + 1
      if state.visits[itemId] == nil {
        if let last = state.lastEnded, textEquals(last.itemId, itemId), now &- last.ended <= 10_000
        {
          state.visits[itemId] = last.started
        } else {
          state.visits[itemId] = now
        }
      }
      state.publications.append(ModelStringSet(state.active.keys))
      return state.changed()
    }
    publishActiveItems()
    signal.complete()
    return ReaderWorkLease { [self] in endReaderSession(itemId: itemId) }
  }
  private func endReaderSession(itemId: String) {
    let signal = state.withLock { state -> ReaderWorkSignal? in
      guard let count = state.active[itemId] else { return nil }
      if count <= 1 {
        state.active[itemId] = nil
        if let start = state.visits[itemId] {
          state.visits[itemId] = nil
          state.lastEnded = EndedVisit(itemId: itemId, started: start, ended: nowEpochMillis())
        }
      } else {
        state.active[itemId] = count - 1
      }
      state.publications.append(ModelStringSet(state.active.keys))
      return state.changed()
    }
    publishActiveItems()
    signal?.complete()
  }
  // Preserve mutation order while publishing outside the coordinator's lock (stream callbacks can reenter).
  private func publishActiveItems() {
    let drain = state.withLock { state in
      if state.publishing { return false }
      state.publishing = true
      return true
    }
    guard drain else { return }
    while true {
      let next = state.withLock { state -> ModelStringSet? in
        if state.publications.isEmpty {
          state.publishing = false
          return nil
        }
        return state.publications.removeFirst()
      }
      guard let next else { return }
      activeReaderItemIds.set(next)
    }
  }
  public func runVisiblePageLoad<T: Sendable>(itemId: String, block: @Sendable () async throws -> T)
    async rethrows -> T
  {
    let signal = state.withLock { state in
      state.visible[itemId] = (state.visible[itemId] ?? 0) + 1
      return state.changed()
    }
    signal.complete()
    defer { endVisiblePageLoad(itemId: itemId) }
    return try await block()
  }
  private func endVisiblePageLoad(itemId: String) {
    let signal = state.withLock { state -> ReaderWorkSignal? in
      guard let count = state.visible[itemId] else { return nil }
      state.visible[itemId] = count <= 1 ? nil : count - 1
      return state.changed()
    }
    signal?.complete()
  }
  public func awaitBackgroundWorkAllowed() async throws {
    while true {
      try Task.checkCancellation()
      let wait = state.withLock { state -> (ReaderWorkSignal, Int64?)? in
        if !state.active.isEmpty { return (state.signal, nil) }
        let remaining = state.openingUntil &- nowEpochMillis()
        return remaining > 0 ? (state.signal, remaining) : nil
      }
      guard let (signal, remaining) = wait else { return }
      if let remaining {
        try await withThrowingTaskGroup(of: Void.self) { group in
          group.addTask { try await signal.wait() }
          group.addTask { try await self.sleep(remaining) }
          defer { group.cancelAll() }
          _ = try await group.next()
        }
      } else {
        try await signal.wait()
      }
    }
  }
  public func awaitReaderBestEffortWorkAllowed() async throws {
    while true {
      try Task.checkCancellation()
      guard let signal = state.withLock({ $0.visible.isEmpty ? nil : $0.signal }) else { return }
      try await signal.wait()
    }
  }
  var waiterCount: Int { state.withLock { $0.signal }.waiterCount }
}
public final class ReaderWorkLease: Sendable {
  private let closed = Mutex(false)
  private let release: @Sendable () -> Void
  init(release: @escaping @Sendable () -> Void) { self.release = release }
  public func close() {
    let first = closed.withLock { closed in
      if closed { return false }
      closed = true
      return true
    }
    if first { release() }
  }
}
