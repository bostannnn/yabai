import Foundation
import Synchronization

/// Caller-owned lifetime for application work. Cancellation is sticky; completed tasks are removed.
public final class TaskScope: Sendable {
  private struct State {
    var cancelled = false
    var tasks: [UUID: Task<Void, any Error>] = [:]
  }
  private let state = Mutex(State())
  public init() {}
  package var isCancelled: Bool { state.withLock { $0.cancelled } }
  internal var trackedTaskCount: Int { state.withLock { $0.tasks.count } }

  @discardableResult
  public func launch(_ operation: @escaping @Sendable () async throws -> Void) -> Task<
    Void, any Error
  > {
    let id = UUID()
    return state.withLock { state in
      let task = Task { [weak self] in
        // The registration lock ensures cancellation is installed before the operation starts.
        self?.state.withLock { _ in () }
        defer { self?.state.withLock { $0.tasks[id] = nil } }
        try await operation()
      }
      state.tasks[id] = task
      if state.cancelled { task.cancel() }
      return task
    }
  }

  public func cancel() {
    // Cancel outside the lock: `Task.cancel()` runs cancellation handlers synchronously, and a
    // handler may launch on this scope. Tasks launched after the flag is set start cancelled.
    let tasks = state.withLock {
      $0.cancelled = true
      return Array($0.tasks.values)
    }
    for task in tasks { task.cancel() }
  }
}
