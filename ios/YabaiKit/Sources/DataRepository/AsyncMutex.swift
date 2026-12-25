import Foundation
import Synchronization

/// FIFO mutual exclusion that remains held across suspension. Cancellation removes queued waiters.
/// Continuations are always resumed after releasing the state lock: a task being cancelled is held by the runtime
/// while `onCancel` waits for that lock, and resuming the same task inside the lock waits for the runtime.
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
        let result: Result<Void, any Error>? = state.withLock { state in
          if ticket.cancelled.withLock({ $0 }) || Task.isCancelled { return .failure(CancellationError()) }
          if !state.locked {
            state.locked = true
            return .success(())
          }
          state.waiters.append(Waiter(id: ticket.id, continuation: continuation))
          return nil
        }
        if let result { continuation.resume(with: result) }
      }
    } onCancel: {
      let continuation = self.state.withLock { state -> CheckedContinuation<Void, any Error>? in
        ticket.cancelled.withLock { $0 = true }
        guard let index = state.waiters.firstIndex(where: { $0.id == ticket.id }) else { return nil }
        return state.waiters.remove(at: index).continuation
      }
      continuation?.resume(throwing: CancellationError())
    }
    // If cancellation races with the handoff, return the permit before throwing.
    if Task.isCancelled { unlock(); throw CancellationError() }
  }
  public func unlock() {
    let continuation = state.withLock { state -> CheckedContinuation<Void, any Error>? in
      if !state.waiters.isEmpty { return state.waiters.removeFirst().continuation }
      state.locked = false
      return nil
    }
    continuation?.resume()
  }
  public func withLock<T: Sendable>(_ operation: @Sendable () async throws -> T) async throws -> T {
    try await lock()
    defer { unlock() }
    return try await operation()
  }
}
