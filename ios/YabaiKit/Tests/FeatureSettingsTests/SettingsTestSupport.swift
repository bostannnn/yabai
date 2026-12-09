import CoreCommon
import CoreModel
import Foundation
import Synchronization

func settingsTestMoment(
  _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, zone: TimeZone = .current
) -> Int64 {
  var calendar = Calendar(identifier: .gregorian)
  calendar.locale = Locale(identifier: "en_US_POSIX")
  calendar.timeZone = zone
  let date = calendar.date(
    from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
  return Int64(date.timeIntervalSince1970 * 1000)
}

enum SettingsTestError: Error { case timeout, ended, failure }

func settingsFirstValue<Value: Equatable & Sendable>(
  _ flow: CurrentValueFlow<Value>, where predicate: @escaping @Sendable (Value) -> Bool
) async throws -> Value {
  try await withThrowingTaskGroup(of: Value.self) { group in
    group.addTask {
      for try await value in flow { if predicate(value) { return value } }
      throw SettingsTestError.ended
    }
    group.addTask {
      try await Task.sleep(for: .seconds(3))
      throw SettingsTestError.timeout
    }
    defer { group.cancelAll() }
    guard let value = try await group.next() else { throw SettingsTestError.ended }
    return value
  }
}

final class SettingsRecordingStartupPreferences: StartupPreferences {
  let values = CurrentValueFlow<ModelStringMap<String>>([:])
  let commits = CurrentValueFlow(0)
  let applies = CurrentValueFlow(0)
  func getString(_ key: String) -> String? { values.value[key] }
  private let typedValues = CurrentValueFlow<ModelStringMap<PreferenceValue>>([:])
  func getInt(_ key: String) -> Int32? { PreferencesSnapshot(typedValues.value).int(key) }
  func getBoolean(_ key: String) -> Bool? { PreferencesSnapshot(typedValues.value).boolean(key) }
  @discardableResult func commit(_ edit: StartupPreferencesEdit) -> Bool {
    for change in edit.changes {
      switch change {
      case .putString(let key, let value):
        values.update { $0[key] = value }; typedValues.update { $0[key] = nil }
      case .putInt(let key, let value):
        values.update { $0[key] = nil }; typedValues.update { $0[key] = .int(value) }
      case .putBoolean(let key, let value):
        values.update { $0[key] = nil }; typedValues.update { $0[key] = .boolean(value) }
      case .remove(let key):
        values.update { $0[key] = nil }; typedValues.update { $0[key] = nil }
      }
    }
    commits.update { $0 += 1 }
    return true
  }

  @discardableResult
  func putStringCommitted(_ value: String, forKey key: String) -> Bool {
    values.update { $0[key] = value }
    commits.update { $0 += 1 }
    return true
  }
  func putStringApplied(_ value: String, forKey key: String) {
    values.update { $0[key] = value }
    applies.update { $0 += 1 }
  }
}

/// The first collection waits for the test to fail it; retries wait for explicit recovery data.
/// No continuation is yielded, finished or cancelled under this test double's lock.
final class SettingsControlledDataStore: PreferencesDataStore {
  private struct State {
    var snapshot = PreferencesSnapshot()
    var observers: [UUID: AsyncThrowingStream<PreferencesSnapshot, any Error>.Continuation] = [:]
  }
  private let state = Mutex(State())
  let collections = CurrentValueFlow(0)
  var snapshot: PreferencesSnapshot { state.withLock { $0.snapshot } }
  var data: ModelFlow<PreferencesSnapshot> {
    ModelFlow { [self] in
      AsyncThrowingStream { continuation in
        let id = UUID()
        state.withLock { $0.observers[id] = continuation }
        continuation.onTermination = { [weak self] _ in
          self?.state.withLock { $0.observers[id] = nil }
        }
        collections.update { $0 += 1 }
      }
    }
  }
  func emit(_ snapshot: PreferencesSnapshot) {
    let observers = state.withLock {
      $0.snapshot = snapshot
      return Array($0.observers.values)
    }
    for observer in observers { observer.yield(snapshot) }
  }
  func fail(_ error: any Error = PreferencesIOError()) {
    let observers = state.withLock {
      let observers = Array($0.observers.values)
      $0.observers.removeAll()
      return observers
    }
    for observer in observers { observer.finish(throwing: error) }
  }
  func edit(_ mutation: @Sendable (inout MutablePreferences) throws -> Void) async throws {
    try Task.checkCancellation()
    try state.withLock {
      var preferences = MutablePreferences($0.snapshot)
      try mutation(&preferences)
      $0.snapshot = preferences.snapshot
    }
    // Deliberately silent: verifies setThemeMode commits independently of observation.
  }
}
