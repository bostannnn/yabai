// Port of LibrarySeriesRoots.kt. Keep behavior aligned with Android.
import Foundation

public struct LibrarySeriesGrouping: Hashable, Sendable, ModelCopying {
  public var rootItems: [ReadableItem]
  public var issuesBySeriesKey: ModelStringMap<[ReadableItem]>

  public init(
    rootItems: [ReadableItem] = [],
    issuesBySeriesKey: ModelStringMap<[ReadableItem]> = [:]
  ) {
    self.rootItems = rootItems
    self.issuesBySeriesKey = issuesBySeriesKey
  }
}

public struct LibraryGridRoot: Hashable, Sendable, ModelCopying {
  public var root: ReadableItem
  public var memberItemIds: [String]

  public init(
    root: ReadableItem,
    memberItemIds: [String]
  ) {
    self.root = root
    self.memberItemIds = memberItemIds
  }
}
public func deriveGridRootsWithMembers(sourceType: SourceType, sourceItems: [ReadableItem])
  throws -> [LibraryGridRoot]
{
  switch sourceType {
  case .KAVITA: try deriveKavitaSeriesGrouping(sourceItems).toGridRoots()
  case .STUMP: try deriveStumpSeriesGrouping(sourceItems).toGridRoots()
  case .GRIMMORY, .LOCAL: sourceItems.map { LibraryGridRoot(root: $0, memberItemIds: [$0.id]) }
  }
}
extension LibrarySeriesGrouping {
  fileprivate func toGridRoots() -> [LibraryGridRoot] {
    rootItems.map { root in
      let key =
        root.isKavitaSeriesContainer() || root.isStumpSeriesContainer() ? root.remoteId : nil
      return LibraryGridRoot(
        root: root, memberItemIds: key.flatMap { issuesBySeriesKey[$0]?.map(\.id) } ?? [root.id])
    }
  }
}
public func deriveKavitaSeriesGrouping(_ kavitaItems: [ReadableItem]) throws
  -> LibrarySeriesGrouping
{
  try deriveSeriesGrouping(
    kavitaItems, keyOf: { $0.kavitaSeriesGroupKey() }, factory: buildKavitaSeriesContainer)
}
public func deriveStumpSeriesGrouping(_ stumpItems: [ReadableItem]) throws -> LibrarySeriesGrouping
{
  try deriveSeriesGrouping(
    stumpItems, keyOf: { $0.stumpSeriesGroupKey() }, factory: buildStumpSeriesContainer)
}
private func deriveSeriesGrouping(
  _ items: [ReadableItem], keyOf: (ReadableItem) -> String?,
  factory: (String, [ReadableItem]) throws -> ReadableItem
) throws -> LibrarySeriesGrouping {
  var groups: ModelStringMap<[ReadableItem]> = [:]
  var order: [String] = []
  for item in items {
    guard let key = keyOf(item), !item.isKavitaSeriesContainer(), !item.isStumpSeriesContainer()
    else { continue }
    if groups[key] == nil { order.append(key) }
    groups[key, default: []].append(item)
  }
  let direct = items.filter { keyOf($0) == nil }
  return LibrarySeriesGrouping(
    rootItems: direct
      + (try order.compactMap { key in try groups[key].map { try factory(key, $0) } }),
    issuesBySeriesKey: groups)
}

extension LibrarySeriesGrouping {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.rootItems == rhs.rootItems
      && lhs.issuesBySeriesKey == rhs.issuesBySeriesKey
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.rootItems)
    hasher.combine(self.issuesBySeriesKey)
  }
}
extension LibraryGridRoot {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.root == rhs.root
      && lhs.memberItemIds.map(textKey) == rhs.memberItemIds.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.root)
    hasher.combine(self.memberItemIds.map(textKey))
  }
}
