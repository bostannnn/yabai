import CoreModel
import FeatureLibrary
import Foundation

public struct HomeReadingOrder: Hashable, Sendable, ModelCopying {
  public var underWay: UserListUnderWay
  public var then: [ReadableItem]
  public init(underWay: UserListUnderWay, then: [ReadableItem]) {
    self.underWay = underWay
    self.then = then
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.underWay == rhs.underWay && lhs.then == rhs.then
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.underWay)
    hasher.combine(self.then)
  }
}

extension HomeReadingOrder {
  public var overline: String {
    "Next in \(underWay.list.name) · \(underWay.position) of \(underWay.count)"
  }
  public var thenLine: String? {
    then.isEmpty ? nil : "Then " + then.map { $0.libraryBookTitle() }.joined(separator: ", ")
  }
}
public func homeReadingOrder(
  _ lists: [UserList], _ itemsById: ModelStringMap<ReadableItem>,
  _ progressByItemId: ModelStringMap<ItemProgressSummary>, _ sourceType: SourceType
) -> HomeReadingOrder? {
  guard let underWay = readingOrderUnderWay(lists, itemsById, progressByItemId) else { return nil }
  // Kotlin maxByOrNull chooses the first maximum, including tied clocks.
  var last: (key: String, value: ItemProgressSummary)?
  for pair in progressByItemId {
    if last == nil || pair.value.lastReadAtEpochMillis > (last?.value.lastReadAtEpochMillis ?? 0) {
      last = pair
    }
  }
  guard let last, last.value.isFinished, underWay.list.contains(last.key),
    underWay.next.item?.sourceType == sourceType
  else { return nil }
  let after = underWay.list.books(itemsById, progressByItemId).dropFirst(underWay.position).filter {
    !$0.isFinished && !$0.isMissing
  }.compactMap(\.item).prefix(2)
  return HomeReadingOrder(underWay: underWay, then: Array(after))
}
