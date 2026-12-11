import CoreModel
import FeatureReaderCore

extension ModelStringMap where Value == ReaderProgressSnapshot {
  public func heldAtBookEnd(openItemIds: ModelStringSet) -> ModelStringSet {
    ModelStringSet(openItemIds.filter { self[$0]?.isAtBookEnd() == true })
  }
}
extension Array where Element == ReadableItem {
  public func withoutHeld(heldItemIds: ModelStringSet) -> [ReadableItem] {
    heldItemIds.isEmpty ? self : filter { !heldItemIds.contains($0.id) }
  }
}
private let BookEndPercent = 0.995
extension ReaderProgressSnapshot {
  fileprivate func isAtBookEnd() -> Bool { isFinished || (percent ?? 0) >= BookEndPercent }
}
