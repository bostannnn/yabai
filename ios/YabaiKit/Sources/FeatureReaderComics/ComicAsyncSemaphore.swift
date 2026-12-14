import Foundation
import Synchronization

/// FIFO permits. Continuations are always resumed after releasing the state lock.
public final class ComicAsyncSemaphore: Sendable {
  private final class Ticket: Sendable {
    let id = UUID()
    let cancelled = Mutex(false)
  }
  private struct Waiter { let id: UUID; let continuation: CheckedContinuation<Void, any Error> }
  private struct State { var permits: Int; var waiters: [Waiter] = [] }
  private let state: Mutex<State>
  public init(permits: Int) { state = Mutex(State(permits: permits)) }
  var queuedWaiterCount: Int { state.withLock { $0.waiters.count } }
  func acquire() async throws {
    let ticket = Ticket()
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
        let result: Result<Void, any Error>? = state.withLock { state in
          if ticket.cancelled.withLock({ $0 }) || Task.isCancelled { return .failure(CancellationError()) }
          if state.permits > 0 { state.permits -= 1; return .success(()) }
          state.waiters.append(Waiter(id: ticket.id, continuation: continuation)); return nil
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
    if Task.isCancelled { release(); throw CancellationError() }
  }
  func release() {
    let continuation = state.withLock { state -> CheckedContinuation<Void, any Error>? in
      if !state.waiters.isEmpty { return state.waiters.removeFirst().continuation }
      state.permits += 1; return nil
    }
    continuation?.resume()
  }
  public func withPermit<T: Sendable>(_ operation: @Sendable () async throws -> T) async throws -> T {
    try await acquire(); defer { release() }; return try await operation()
  }
}
