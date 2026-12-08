import CoreModel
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

public protocol StoredSourceSession: Equatable, Sendable {
  var sourceType: SourceType { get }
  var displayName: String { get }
  var baseUrl: String { get }
  var backupBaseUrl: String? { get }
  var activeBaseUrl: String? { get }
  var username: String { get }
}
public protocol AddressedSession: StoredSourceSession {
  func withActiveBaseUrl(_ activeBaseUrl: String) -> Self
}
public protocol SourceSessionStore<Session>: Sendable {
  associatedtype Session: StoredSourceSession
  var sessionFlow: CurrentValueFlow<Session?> { get }
  func save(session: Session) async throws
  func clear() async throws
}
extension SourceSessionStore {
  public func activeSessionFor(item: ReadableItem) -> Session? {
    sessionFlow.value.flatMap { $0.sourceType == item.sourceType ? $0 : nil }
  }
}
extension StoredSourceSession {
  public func matchesServerIdentity(baseUrl: String, backupBaseUrl: String?, username: String) -> Bool {
    guard textEquals(self.username, username) else { return false }
    let requested = ModelStringSet([baseUrl] + [nonblank(backupBaseUrl)].compactMap { $0 })
    return configuredBaseUrlCandidates().contains { requested.contains($0) }
  }
  public func configuredBaseUrlCandidates() -> [String] {
    Array(ModelStringSet([baseUrl] + [nonblank(backupBaseUrl)].compactMap { $0 }))
  }
  public func baseUrlCandidates() -> [String] {
    Array(ModelStringSet([nonblank(activeBaseUrl)].compactMap { $0 } + configuredBaseUrlCandidates()))
  }
}
extension Array where Element == ReadableItem {
  public func forSource(_ sourceType: SourceType) -> [ReadableItem] { filter { $0.sourceType == sourceType } }
}
