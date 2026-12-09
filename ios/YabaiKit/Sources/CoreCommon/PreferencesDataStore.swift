import CoreModel
import Foundation
import Synchronization

public struct PreferencesIOError: Error, Sendable {
  public init() {}
}

public enum PreferenceValue: Hashable, Sendable {
  case string(String)
  case boolean(Bool)
  case int(Int32)
  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.string(let a), .string(let b)): textEquals(a, b)
    case (.boolean(let a), .boolean(let b)): a == b
    case (.int(let a), .int(let b)): a == b
    default: false
    }
  }
  public func hash(into hasher: inout Hasher) {
    switch self {
    case .string(let value):
      hasher.combine(0)
      hasher.combine(textKey(value))
    case .int(let value):
      hasher.combine(2)
      hasher.combine(value)
    case .boolean(let value):
      hasher.combine(1)
      hasher.combine(value)
    }
  }
}

public struct PreferencesSnapshot: Hashable, Sendable {
  public let values: ModelStringMap<PreferenceValue>
  public init(_ values: ModelStringMap<PreferenceValue> = [:]) { self.values = values }
  public func string(_ key: String) -> String? {
    if case .string(let value) = values[key] { return value }
    return nil
  }
  public func int(_ key: String) -> Int32? {
    if case .int(let value) = values[key] { return value }
    return nil
  }
  public func boolean(_ key: String) -> Bool? {
    if case .boolean(let value) = values[key] { return value }
    return nil
  }
}

public struct MutablePreferences: Sendable {
  public var values: ModelStringMap<PreferenceValue>
  public init(_ snapshot: PreferencesSnapshot = PreferencesSnapshot()) { values = snapshot.values }
  public subscript(key: String) -> PreferenceValue? {
    get { values[key] }
    set { values[key] = newValue }
  }
  public var snapshot: PreferencesSnapshot { PreferencesSnapshot(values) }
}

public protocol PreferencesDataStore: Sendable {
  var data: ModelFlow<PreferencesSnapshot> { get }
  func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws
}

/// One serialization/observation domain per suite, shared by every live store in this process.
public final class UserDefaultsPreferencesDataStore: PreferencesDataStore {
  private final class Backend: Sendable {
    let suiteName: String
    let observers = Mutex<[UUID: AsyncThrowingStream<PreferencesSnapshot, any Error>.Continuation]>(
      [:])
    init(_ suiteName: String) { self.suiteName = suiteName }
    func read(_ defaults: UserDefaults) -> PreferencesSnapshot {
      let domain = defaults.persistentDomain(forName: suiteName) ?? [:]
      // An ordered entry array preserves Kotlin map order and literal string keys. Native
      // UserDefaults dictionaries would merge canonically equivalent Swift String keys.
      let entries = domain["entries"] as? [[String: Any]] ?? []
      var values = ModelStringMap<PreferenceValue>()
      for entry in entries {
        guard let key = entry["key"] as? String else { continue }
        if let string = entry["string"] as? String {
          values[key] = .string(string)
        } else if let integer = entry["int"] as? Int32 {
          values[key] = .int(integer)
        } else if let bool = entry["boolean"] as? Bool {
          values[key] = .boolean(bool)
        }
      }
      return PreferencesSnapshot(values)
    }
  }
  private struct WeakBackend { weak var value: Backend? }
  private static let backends = Mutex<[[UInt16]: WeakBackend]>([:])
  private let backend: Backend
  public init(suiteName: String) {
    backend = Self.backends.withLock {
      let key = textKey(suiteName)
      if let existing = $0[key]?.value { return existing }
      $0 = $0.filter { $0.value.value != nil }
      let created = Backend(suiteName)
      $0[key] = WeakBackend(value: created)
      return created
    }
  }
  public var data: ModelFlow<PreferencesSnapshot> {
    ModelFlow { [backend] in
      AsyncThrowingStream { continuation in
        let id = UUID()
        backend.observers.withLock {
          guard let defaults = UserDefaults(suiteName: backend.suiteName) else {
            continuation.finish(throwing: PreferencesIOError())
            return
          }
          $0[id] = continuation
          continuation.yield(backend.read(defaults))
        }
        // AsyncThrowingStream runs onTermination under its own lock, and `edit` yields under
        // ours: waiting for ours here deadlocks against a concurrent edit. When ours is busy,
        // the next edit drops the ended stream instead.
        continuation.onTermination = { [weak backend] _ in
          _ = backend?.observers.withLockIfAvailable { $0[id] = nil }
        }
      }
    }
  }
  public func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws {
    try Task.checkCancellation()
    try backend.observers.withLock { observers in
      guard let defaults = UserDefaults(suiteName: backend.suiteName) else {
        throw PreferencesIOError()
      }
      var preferences = MutablePreferences(backend.read(defaults))
      try mutation(&preferences)
      try Task.checkCancellation()
      var entries: [[String: Any]] = []
      for (key, value) in preferences.values {
        switch value {
        case .string(let string): entries.append(["key": key, "string": string])
        case .int(let integer): entries.append(["key": key, "int": integer])
        case .boolean(let bool): entries.append(["key": key, "boolean": bool])
        }
      }
      defaults.setPersistentDomain(["entries": entries], forName: backend.suiteName)
      let snapshot = preferences.snapshot
      // A stream that ended drops out here; see the note in `data`.
      observers = observers.filter { _, observer in
        if case .terminated = observer.yield(snapshot) { return false }
        return true
      }
    }
  }
}

/// The reader stores share DataStore's IOException-only retry policy.
public func collectPreferences(
  dataStore: any PreferencesDataStore,
  ioRetryDelayMillis: Int64,
  receive: @Sendable (PreferencesSnapshot) -> Void
) async throws {
  while true {
    do {
      for try await snapshot in dataStore.data {
        try Task.checkCancellation()
        receive(snapshot)
      }
      return
    } catch {
      try Task.checkCancellation()
      guard error is PreferencesIOError else { throw error }
      receive(PreferencesSnapshot())
      if ioRetryDelayMillis > 0 { try await Task.sleep(for: .milliseconds(ioRetryDelayMillis)) }
    }
  }
}
