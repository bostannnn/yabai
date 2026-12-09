import CoreModel
import Foundation
import Synchronization

public protocol DeepLKeyStore: Sendable {
  var key: ModelFlow<String?> { get }
  func save(key: String) async throws
  func clear() async throws
}
public protocol DeepLSecretStorage: Sendable {
  func read(account: String) throws -> Data?
  func write(account: String, data: Data) throws
  func delete(account: String) throws
}

public final class SecureDeepLKeyStore: DeepLKeyStore {
  private let storage: any DeepLSecretStorage
  private struct State {
    var observers: [UUID: AsyncThrowingStream<String?, any Error>.Continuation] = [:]
    var pending: [Delivery] = []
    var draining = false
  }
  private struct Delivery {
    let value: String?
    let observers: [AsyncThrowingStream<String?, any Error>.Continuation]
  }
  private let state = Mutex(State())
  public init(storage: any DeepLSecretStorage) { self.storage = storage }
  public var key: ModelFlow<String?> {
    ModelFlow { [self] in
      AsyncThrowingStream { continuation in
        let id = UUID()
        let drain = state.withLock {
          $0.observers[id] = continuation
          let saved = (try? storage.read(account: "deepl_key")).flatMap {
            String(data: $0, encoding: .utf8)
          }
          return Self.enqueue(Delivery(value: saved, observers: [continuation]), into: &$0)
        }
        if drain { drainDeliveries() }
        continuation.onTermination = { [weak self] _ in
          self?.state.withLock { $0.observers[id] = nil }
        }
      }
    }
  }
  public func save(key: String) async throws {
    try Task.checkCancellation()
    let value = trimmed(key)
    let drain = try state.withLock {
      try storage.write(account: "deepl_key", data: Data(value.utf8))
      return Self.enqueue(Delivery(value: value, observers: Array($0.observers.values)), into: &$0)
    }
    if drain { drainDeliveries() }
  }
  public func clear() async throws {
    try Task.checkCancellation()
    let drain = try state.withLock {
      try storage.delete(account: "deepl_key")
      return Self.enqueue(Delivery(value: nil, observers: Array($0.observers.values)), into: &$0)
    }
    if drain { drainDeliveries() }
  }
  private static func enqueue(_ delivery: Delivery, into state: inout State) -> Bool {
    state.pending.append(delivery)
    if state.draining { return false }
    state.draining = true
    return true
  }
  // One publisher preserves write/subscription order without yielding under the storage lock.
  private func drainDeliveries() {
    while let delivery = state.withLock({ state -> Delivery? in
      if state.pending.isEmpty {
        state.draining = false
        return nil
      }
      return state.pending.removeFirst()
    }) {
      for observer in delivery.observers { observer.yield(delivery.value) }
    }
  }
}
