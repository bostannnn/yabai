import CoreCommon
import CoreModel

public let COLD_START_LIBRARY_ORDER_LIMIT = 240
public protocol ColdStartLibraryOrderStore: Sendable {
  func save(sourceType: SourceType, orderedItemIds: [String])
  func restore(sourceType: SourceType) -> [String]
}

public struct SharedPreferencesColdStartLibraryOrderStore: ColdStartLibraryOrderStore {
  private let preferences: any StartupPreferences
  public init(
    preferences: any StartupPreferences = UserDefaultsStartupPreferences(
      suiteName: "cold_start_library_order")
  ) {
    self.preferences = preferences
  }
  public func save(sourceType: SourceType, orderedItemIds: [String]) {
    var ids = ModelStringSet()
    for id in orderedItemIds where nonblank(id) != nil && !id.utf16.contains(10) {
      ids.insert(id)
      if ids.count == COLD_START_LIBRARY_ORDER_LIMIT { break }
    }
    preferences.putStringApplied(ids.joined(separator: "\n"), forKey: sourceType.rawValue)
  }
  public func restore(sourceType: SourceType) -> [String] {
    guard let raw = preferences.getString(sourceType.rawValue) else { return [] }
    return raw.utf16.split(separator: 10).map { String(decoding: $0, as: UTF16.self) }.filter {
      nonblank($0) != nil
    }
  }
}
