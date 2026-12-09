import CoreModel
import Synchronization

/// Android LruCache access order, including eviction of an oversized inserted entry.
final class ComicSizedLRU<Value: Sendable>: Sendable {
  private struct Entry { let key: String; let value: Value; let size: Int }
  private struct State { var entries: [Entry] = []; var size = 0 }
  private let state = Mutex(State())
  private let maximum: Int
  private let sizeOf: @Sendable (Value) -> Int
  init(maximum: Int, sizeOf: @escaping @Sendable (Value) -> Int = { _ in 1 }) {
    self.maximum = maximum; self.sizeOf = sizeOf
  }
  subscript(key: String) -> Value? {
    state.withLock { state in
      guard let index = state.entries.firstIndex(where: { textEquals($0.key, key) }) else { return nil }
      let entry = state.entries.remove(at: index)
      state.entries.append(entry)
      return entry.value
    }
  }
  func put(_ key: String, _ value: Value) {
    let size = sizeOf(value)
    state.withLock { state in
      if let index = state.entries.firstIndex(where: { textEquals($0.key, key) }) {
        state.size -= state.entries.remove(at: index).size
      }
      state.entries.append(Entry(key: key, value: value, size: size)); state.size += size
      while state.size > maximum, !state.entries.isEmpty { state.size -= state.entries.removeFirst().size }
    }
  }
  func remove(_ key: String) {
    state.withLock { state in
      if let index = state.entries.firstIndex(where: { textEquals($0.key, key) }) {
        state.size -= state.entries.remove(at: index).size
      }
    }
  }
  var snapshot: [String] { state.withLock { $0.entries.map(\.key) } }
  var size: Int { state.withLock { $0.size } }
  func removeKeys(_ predicate: (String) -> Bool) { for key in snapshot.filter(predicate) { remove(key) } }
  func evictAll() { state.withLock { $0 = State() } }
}
