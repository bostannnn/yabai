import Foundation
import Synchronization

/// StateFlow's synchronous current value and conflated, distinct updates, backed by ModelFlow.
public final class CurrentValueFlow<Value: Equatable & Sendable>: AsyncSequence, Sendable {
  public typealias Element = Value
  public typealias AsyncIterator = ModelFlow<Value>.AsyncIterator
  private struct State: Sendable {
    var value: Value
    var observers: [UUID: AsyncThrowingStream<Value, any Error>.Continuation] = [:]
  }
  private let state: Mutex<State>
  public init(_ value: Value) { state = Mutex(State(value: value)) }
  public var value: Value { state.withLock { $0.value } }
  public func update(_ transform: (inout Value) -> Void) {
    state.withLock { state in
      let old = state.value
      transform(&state.value)
      guard old != state.value else { return }
      let value = state.value
      // A stream that ended drops out here; see the note in `flow`.
      state.observers = state.observers.filter { _, observer in
        if case .terminated = observer.yield(value) { return false }
        return true
      }
    }
  }
  public func set(_ value: Value) { update { $0 = value } }
  public var flow: ModelFlow<Value> {
    ModelFlow(currentValue: { self.value }) { [self] in
      AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
        let id = UUID()
        state.withLock {
          $0.observers[id] = continuation
          continuation.yield($0.value)
        }
        // AsyncThrowingStream runs onTermination under its own lock, and `update` yields under
        // ours: waiting for ours here deadlocks against a concurrent update. When ours is busy,
        // the next update drops the ended stream instead.
        continuation.onTermination = { [weak self] _ in
          _ = self?.state.withLockIfAvailable { $0.observers[id] = nil }
        }
      }
    }
  }
  public func makeAsyncIterator() -> AsyncIterator { flow.makeAsyncIterator() }
}

