import CoreModel
import Foundation
import Synchronization

public final class DownloadedRemoteComicCacheInvalidationDispatcher: Sendable {
  private struct Observer { let id: UUID; let itemId: [UInt16]; let continuation: AsyncStream<Void>.Continuation }
  private struct State {
    var listeners: [@Sendable (String) -> Void] = []
    var observers: [Observer] = []
  }
  private let state = Mutex(State())
  public init() {}
  public func register(listener: @escaping @Sendable (String) -> Void) { state.withLock { $0.listeners.append(listener) } }
  public func observeInvalidations(itemId: String) -> AsyncStream<Void> {
    AsyncStream(bufferingPolicy: .bufferingOldest(16)) { continuation in
      let id = UUID()
      state.withLock { $0.observers.append(Observer(id: id, itemId: textKey(itemId), continuation: continuation)) }
      continuation.onTermination = { [weak self] _ in
        self?.state.withLock { $0.observers.removeAll { $0.id == id } }
      }
    }
  }
  public func invalidate(itemId: String) {
    let (observers, listeners) = state.withLock { ($0.observers.filter { $0.itemId == textKey(itemId) }, $0.listeners) }
    for observer in observers { observer.continuation.yield(()) }
    for listener in listeners { listener(itemId) }
  }
}
