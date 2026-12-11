import CoreDatabase
import CoreModel
import FeatureReaderCore

extension ReadingProgressEntity {
  public func toSnapshot() -> ReaderProgressSnapshot {
    ReaderProgressSnapshot(
      itemId: itemId, locatorType: locatorType.enumValueOrDefault(defaultValue: .PAGE),
      page: page, cfi: cfi, percent: percent, isFinished: isFinished,
      isExplicitUnreadReset: isExplicitUnreadReset,
      syncState: syncState.enumValueOrDefault(defaultValue: .CLEAN),
      updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
extension ReaderProgressSnapshot {
  public func toEntity() -> ReadingProgressEntity {
    ReadingProgressEntity(
      itemId: itemId, locatorType: locatorType.rawValue, page: page, cfi: cfi, percent: percent,
      isFinished: isFinished, isExplicitUnreadReset: isExplicitUnreadReset,
      syncState: syncState.rawValue, updatedAtEpochMillis: updatedAtEpochMillis)
  }
}
