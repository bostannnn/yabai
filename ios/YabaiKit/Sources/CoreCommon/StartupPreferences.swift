import CoreFoundation
import Foundation
import Synchronization

/// Separate synchronous startup cache, matching SharedPreferences commit/apply call sites.
public protocol StartupPreferences: Sendable {
  func getInt(_ key: String) -> Int32?
  func getBoolean(_ key: String) -> Bool?
  @discardableResult func commit(_ edit: StartupPreferencesEdit) -> Bool
  func apply(_ edit: StartupPreferencesEdit)
  func getString(_ key: String) -> String?
  @discardableResult func putStringCommitted(_ value: String, forKey key: String) -> Bool
  func putStringApplied(_ value: String, forKey key: String)
}

extension StartupPreferences {
  public func apply(_ edit: StartupPreferencesEdit) { commit(edit) }
}

public final class UserDefaultsStartupPreferences: StartupPreferences {
  private static let editLock = Mutex<Void>(())
  private let suiteName: String
  public init(suiteName: String) { self.suiteName = suiteName }
  public func getInt(_ key: String) -> Int32? {
    guard let value = UserDefaults(suiteName: suiteName)?.object(forKey: key) as? NSNumber,
      CFGetTypeID(value) != CFBooleanGetTypeID()
    else { return nil }
    return value as? Int32
  }
  public func getBoolean(_ key: String) -> Bool? {
    guard let value = UserDefaults(suiteName: suiteName)?.object(forKey: key) as? NSNumber,
      CFGetTypeID(value) == CFBooleanGetTypeID()
    else { return nil }
    return value.boolValue
  }
  /// Applies the changes key by key under the lock every writer of this process takes, so keys the edit
  /// does not name are merged, never replaced from an earlier snapshot (as a SharedPreferences editor).
  @discardableResult public func commit(_ edit: StartupPreferencesEdit) -> Bool {
    write(edit, synchronize: true)
  }
  public func apply(_ edit: StartupPreferencesEdit) {
    _ = write(edit, synchronize: false)
  }
  private func write(_ edit: StartupPreferencesEdit, synchronize: Bool) -> Bool {
    Self.editLock.withLock { _ in
      guard let defaults = UserDefaults(suiteName: suiteName) else { return false }
      for change in edit.changes {
        switch change {
        case .putString(let key, let value): defaults.set(value, forKey: key)
        case .putInt(let key, let value): defaults.set(NSNumber(value: value), forKey: key)
        case .putBoolean(let key, let value): defaults.set(value, forKey: key)
        case .remove(let key): defaults.removeObject(forKey: key)
        }
      }
      return !synchronize || defaults.synchronize()
    }
  }
  public func getString(_ key: String) -> String? {
    UserDefaults(suiteName: suiteName)?.string(forKey: key)
  }
  @discardableResult public func putStringCommitted(_ value: String, forKey key: String) -> Bool {
    Self.editLock.withLock { _ in
      guard let defaults = UserDefaults(suiteName: suiteName) else { return false }
      defaults.set(value, forKey: key)
      return defaults.synchronize()
    }
  }
  public func putStringApplied(_ value: String, forKey key: String) {
    Self.editLock.withLock { _ in UserDefaults(suiteName: suiteName)?.set(value, forKey: key) }
  }
}

/// One ordered SharedPreferences.Editor transaction. A later change of the same key wins.
public struct StartupPreferencesEdit: Sendable {
  public enum Change: Sendable {
    case putString(key: String, value: String)
    case putInt(key: String, value: Int32)
    case putBoolean(key: String, value: Bool)
    case remove(key: String)
  }
  public var changes: [Change]
  public init(_ changes: [Change] = []) { self.changes = changes }
}
