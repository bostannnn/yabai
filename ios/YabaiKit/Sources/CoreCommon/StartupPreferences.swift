import Foundation

/// Separate synchronous startup cache, matching SharedPreferences commit/apply call sites.
public protocol StartupPreferences: Sendable {
  func getString(_ key: String) -> String?
  @discardableResult func putStringCommitted(_ value: String, forKey key: String) -> Bool
  func putStringApplied(_ value: String, forKey key: String)
}

public final class UserDefaultsStartupPreferences: StartupPreferences {
  private let suiteName: String
  public init(suiteName: String) { self.suiteName = suiteName }
  public func getString(_ key: String) -> String? {
    UserDefaults(suiteName: suiteName)?.string(forKey: key)
  }
  @discardableResult public func putStringCommitted(_ value: String, forKey key: String) -> Bool {
    guard let defaults = UserDefaults(suiteName: suiteName) else { return false }
    defaults.set(value, forKey: key)
    return defaults.synchronize()
  }
  public func putStringApplied(_ value: String, forKey key: String) {
    UserDefaults(suiteName: suiteName)?.set(value, forKey: key)
  }
}
