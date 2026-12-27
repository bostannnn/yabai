import CoreModel
import FeatureLibrary

public let KeepDownloadedCount = 3
extension UserList {
  public var showsDownloadSwitch: Bool {
    (kind == .User || kind == .WantToRead) && (!entries.isEmpty || keepNextDownloaded)
  }

  public func nextToKeepDownloaded(
    _ itemsById: ModelStringMap<ReadableItem>,
    _ progressByItemId: ModelStringMap<ItemProgressSummary>, count: Int = KeepDownloadedCount
  ) throws -> [ReadableItem] {
    try takeLists(
      books(itemsById, progressByItemId).filter { !$0.isFinished }.compactMap(\.item).filter {
        $0.supportsOfflineDownload() && !$0.isSeriesContainer()
      }, count)
  }
}
public func booksToKeepDownloaded(
  lists: [UserList], itemsById: ModelStringMap<ReadableItem>,
  progressByItemId: ModelStringMap<ItemProgressSummary>, onDevice: ModelStringSet,
  asked: ModelStringSet
) throws -> [ReadableItem] {
  let next = try lists.filter(\.keepNextDownloaded).flatMap {
    try $0.nextToKeepDownloaded(itemsById, progressByItemId)
  }
  return distinctBy(
    next.filter { !onDevice.contains($0.id) && !asked.contains($0.id) }, { textKey($0.id) })
}
public func keepDownloadedLine(_ next: [ReadableItem], _ onDevice: ModelStringSet, keeping: Bool)
  -> String
{
  if !keeping {
    return
      "The next \(KeepDownloadedCount) unread books from your servers wait on this device, for reading offline."
  }
  if next.isEmpty { return "Nothing to download: no unread book here comes from a server." }
  let ready = next.filter { onDevice.contains($0.id) }
  let coming = next.filter { !onDevice.contains($0.id) }
  var parts: [String] = []
  if !ready.isEmpty { parts.append("\(titles(ready)) \(ready.count == 1 ? "is" : "are") ready") }
  if !coming.isEmpty {
    parts.append("\(titles(coming)) \(coming.count == 1 ? "is on its way" : "are on their way")")
  }
  return parts.joined(separator: "; ") + "."
}
private func titles(_ items: [ReadableItem]) -> String {
  let names = items.map { $0.libraryBookTitle() }
  return names.count == 1
    ? names[0] : names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "")
}
