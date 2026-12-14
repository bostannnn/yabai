import CoreModel
import Foundation

/// Device-local times of successful catalog syncs, also published for the settings page.
public final class SourceSyncTimeStore: Sendable {
  private let suiteName: String?
  public let syncTimes: CurrentValueFlow<ModelOrderedMap<SourceType, Int64>>

  public init(suiteName: String? = "source_sync_times") {
    self.suiteName = suiteName
    syncTimes = CurrentValueFlow(
      Self.readSyncTimes(suiteName.flatMap { UserDefaults(suiteName: $0) }))
  }

  public func markSynced(_ sourceType: SourceType, atEpochMillis: Int64 = currentEpochMillis()) {
    guard let suiteName else { return }
    // Serialize the write and snapshot with publication, so concurrent calls cannot publish stale times.
    syncTimes.update { times in
      let preferences = UserDefaults(suiteName: suiteName)
      preferences?.set(atEpochMillis, forKey: sourceType.rawValue)
      times = Self.readSyncTimes(preferences)
    }
  }

  public func lastSyncedAt(_ sourceType: SourceType) -> Int64? {
    guard let suiteName else { return nil }
    return Self.readTime(sourceType, from: UserDefaults(suiteName: suiteName))
  }

  private static func readTime(_ sourceType: SourceType, from preferences: UserDefaults?) -> Int64?
  {
    guard let value = preferences?.object(forKey: sourceType.rawValue) as? NSNumber else {
      return nil
    }
    let time = value.int64Value
    return time > 0 ? time : nil
  }

  private static func readSyncTimes(_ preferences: UserDefaults?) -> ModelOrderedMap<
    SourceType, Int64
  > {
    ModelOrderedMap(
      SourceType.allCases.compactMap { source in
        readTime(source, from: preferences).map { (source, $0) }
      })
  }
}
