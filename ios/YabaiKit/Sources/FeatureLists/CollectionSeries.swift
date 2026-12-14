import CoreModel

private let KavitaSeriesIdPrefix = "kavita:series:"
public func listItemsById(_ items: [ReadableItem], _ shelves: [ServerShelf]) throws
  -> ModelStringMap<ReadableItem>
{
  var byId = ModelStringMap(items.map { ($0.id, $0) })
  let keys = ModelStringSet(
    shelves.filter { $0.kind == .ServerCollection }.flatMap(\.itemIds).filter {
      literalPrefix($0, KavitaSeriesIdPrefix) && byId[$0] == nil
    }.map { String(decoding: $0.utf16.dropFirst(KavitaSeriesIdPrefix.utf16.count), as: UTF16.self) }
  )
  if keys.isEmpty { return byId }
  var members = ModelStringMap<[ReadableItem]>()
  for item in items where item.sourceType.profile.capabilities.contains(.SERVER_COLLECTIONS) {
    if let key = item.seriesGroupKey() ?? item.kavitaCatalogSeriesKey(), keys.contains(key) {
      members[key, default: []].append(item)
    }
  }
  for (key, group) in members {
    let issues = group.filter { $0.seriesGroupKey().map { textEquals($0, key) } == true }
    let row =
      try issues.isEmpty
      ? group.first : buildSeriesContainer(sourceType: .KAVITA, seriesKey: key, issues: issues)
    if let row { byId[try seriesContainerId(sourceType: .KAVITA, seriesKey: key)] = row }
  }
  return byId
}
