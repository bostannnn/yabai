import Foundation
import Synchronization

/// FIFO mutual exclusion that remains held across suspension. Cancellation removes queued waiters.
public final class AsyncMutex: Sendable {
  private final class Ticket: Sendable {
    let id = UUID()
    let cancelled = Mutex(false)
  }
  private struct Waiter {
    let id: UUID
    let continuation: CheckedContinuation<Void, any Error>
  }
  private struct State {
    var locked = false
    var waiters: [Waiter] = []
  }
  private let state = Mutex(State())
  public init() {}
  var queuedWaiterCount: Int { state.withLock { $0.waiters.count } }
  public func lock() async throws {
    let ticket = Ticket()
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
        state.withLock { state in
          if ticket.cancelled.withLock({ $0 }) || Task.isCancelled {
            continuation.resume(throwing: CancellationError())
          } else if !state.locked {
            state.locked = true
            continuation.resume()
          } else {
            state.waiters.append(Waiter(id: ticket.id, continuation: continuation))
          }
        }
      }
    } onCancel: {
      self.state.withLock { state in
        ticket.cancelled.withLock { $0 = true }
        if let index = state.waiters.firstIndex(where: { $0.id == ticket.id }) {
          state.waiters.remove(at: index).continuation.resume(throwing: CancellationError())
        }
      }
    }
    // If cancellation races with the handoff, return the permit before throwing.
    if Task.isCancelled { unlock(); throw CancellationError() }
  }
  public func unlock() {
    state.withLock { state in
      if state.waiters.isEmpty { state.locked = false }
      else { state.waiters.removeFirst().continuation.resume() }
    }
  }
  public func withLock<T: Sendable>(_ operation: @Sendable () async throws -> T) async throws -> T {
    try await lock()
    defer { unlock() }
    return try await operation()
  }
}
