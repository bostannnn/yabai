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
      for observer in state.observers.values { observer.yield(state.value) }
    }
  }
  public func set(_ value: Value) { update { $0 = value } }
  public var flow: ModelFlow<Value> {
    ModelFlow { [self] in
      AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
        let id = UUID()
        state.withLock {
          $0.observers[id] = continuation
          continuation.yield($0.value)
        }
        continuation.onTermination = { [weak self] _ in
          self?.state.withLock { $0.observers[id] = nil }
        }
      }
    }
  }
  public func makeAsyncIterator() -> AsyncIterator { flow.makeAsyncIterator() }
}

