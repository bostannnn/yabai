import CoreModel
import FeatureLibrary
import YabaiUI

/// The catalogue contains issues. Keep their groups for the stars when the page opens.
public struct FinishedBooks: Sendable {
  public internal(set) var list: UserList
  public let seriesById: ModelStringMap<ReadableItem>
  fileprivate let issuesById: ModelStringMap<[ReadableItem]>

  public func ratings(_ ratingByItemId: ModelStringMap<Int>) -> ModelStringMap<LibraryRatingBadgeState> {
    var result = ModelStringMap<LibraryRatingBadgeState>()
    for entry in list.entries {
      if let rating = ratingByItemId[entry.itemId] { result[entry.itemId] = ratingBadgeState(rating) }
    }
    for (id, issues) in issuesById {
      if let average = seriesAverageRatingBadgeState(issues.compactMap { ratingByItemId[$0.id] }) {
        result[id] = average
      }
    }
    return result
  }
}

private struct SeriesKey: Hashable, Sendable {
  let source: SourceType
  let id: [UInt16]
  init?(_ item: ReadableItem) {
    guard let key = item.seriesGroupKey() else { return nil }
    source = item.sourceType
    id = textKey(key)
  }
}

public func finishedBooks(
  _ items: [ReadableItem], _ progress: ModelStringMap<ItemProgressSummary>, nowEpochMillis: Int64
) throws -> FinishedBooks {
  func readAt(_ item: ReadableItem) -> Int64 { progress[item.id]?.lastReadAtEpochMillis ?? 0 }
  func isRead(_ item: ReadableItem) -> Bool { progress[item.id].readingStatus() == .FINISHED }
  var seen = ModelStringSet()
  var begun = Set<SeriesKey>()
  var finished: [(item: ReadableItem, date: Int64)] = []
  for item in items where !item.isSeriesContainer() && isRead(item) && seen.insert(item.id) {
    if let key = SeriesKey(item) { begun.insert(key) }
    else { finished.append((item, readAt(item))) }
  }

  var seriesById = ModelStringMap<ReadableItem>()
  var issuesById = ModelStringMap<[ReadableItem]>()
  if !begun.isEmpty {
    var groups = ModelOrderedMap<SeriesKey, [ReadableItem]>()
    var seenIssues = ModelStringSet()
    for item in items where !item.isSeriesContainer() {
      guard let key = SeriesKey(item), begun.contains(key), seenIssues.insert(item.id) else { continue }
      groups[key, default: []].append(item)
    }
    for (key, issues) in groups where issues.allSatisfy(isRead) {
      let series = try buildSeriesContainer(sourceType: key.source,
                                            seriesKey: String(decoding: key.id, as: UTF16.self), issues: issues)
      seriesById[series.id] = series
      issuesById[series.id] = issues
      finished.append((series, issues.map(readAt).max() ?? 0))
    }
  }
  let list = UserList(
    id: UserListIds.Finished, name: "Finished", description: "Every book you finish lands here.",
    kind: .Finished, order: .DateAdded, hideFinished: false, createdAtEpochMillis: 0,
    updatedAtEpochMillis: nowEpochMillis, lastOpenedAtEpochMillis: 0,
    entries: finished.sorted { $0.date > $1.date }.enumerated().map { index, pair in
      pair.item.toUserListEntry(position: index, addedAtEpochMillis: pair.date)
    })
  return FinishedBooks(list: list, seriesById: seriesById, issuesById: issuesById)
}

extension Array where Element == UserListBook {
  func finishedSummaryLine() -> String {
    let series = count { $0.item?.isSeriesContainer() == true }
    return [
      count > series ? bookCountLabel(count - series) : nil,
      series > 0 ? "\(appCount(Int32(clamping: series))) series" : nil,
    ].compactMap { $0 }.joined(separator: " · ")
  }
}
