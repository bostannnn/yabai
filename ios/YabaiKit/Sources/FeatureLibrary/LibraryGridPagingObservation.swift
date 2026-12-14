import Synchronization

/// The observer's cancellation and completion boundary. Callbacks always run outside the mutex.
final class LibraryGridPagingObservation: Sendable {
  struct State {
    var cancelled = false
    var load: Task<Void, Error>?
    var finished = false
    var nextWaiter = 0
    var waiters: [Int: AsyncStream<Void>.Continuation] = [:]
  }
  private let state = Mutex(State())
  let wake = AsyncStream<Void>.makeStream()

  func own(_ load: Task<Void, Error>?) {
    let cancelled = state.withLock { state in state.load = load; return state.cancelled }
    if cancelled { load?.cancel() }
  }
  func cancel() {
    let load = state.withLock { state in state.cancelled = true; return state.load }
    load?.cancel()
    wake.continuation.finish()
  }
  func completion() -> AsyncStream<Void> {
    AsyncStream { continuation in
      let (id, finished) = state.withLock { state in
        state.nextWaiter += 1
        if !state.finished { state.waiters[state.nextWaiter] = continuation }
        return (state.nextWaiter, state.finished)
      }
      continuation.onTermination = { [weak self] _ in
        self?.state.withLock { $0.waiters[id] = nil }
      }
      if finished { continuation.finish() }
    }
  }
  func finish() {
    let waiters = state.withLock { state in
      state.finished = true
      state.load = nil
      let waiters = Array(state.waiters.values)
      state.waiters.removeAll()
      return waiters
    }
    for waiter in waiters { waiter.finish() }
  }
}
