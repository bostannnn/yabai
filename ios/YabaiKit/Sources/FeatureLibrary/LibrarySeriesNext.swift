import CoreModel
import Foundation

public struct LibrarySeriesNext: Hashable, Sendable, ModelCopying {
  public var item: ReadableItem
  public var inProgress: Bool
  public init(item: ReadableItem, inProgress: Bool) {
    self.item = item
    self.inProgress = inProgress
  }
}
public func librarySeriesNextIssue(
  issues: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>
) -> LibrarySeriesNext? {
  var reading: ReadableItem?
  var lastRead: Int64?
  for issue in issues {
    if let progress = progressByItemId[issue.id], progress.hasStarted && !progress.isComplete,
      lastRead == nil || progress.lastReadAtEpochMillis > (lastRead ?? 0)
    {
      reading = issue
      lastRead = progress.lastReadAtEpochMillis
    }
  }
  if let reading { return LibrarySeriesNext(item: reading, inProgress: true) }
  let lastFinished = issues.lastIndex { progressByItemId[$0.id]?.isComplete == true } ?? -1
  return issues.dropFirst(lastFinished + 1).first { progressByItemId[$0.id]?.isComplete != true }
    .map { LibrarySeriesNext(item: $0, inProgress: false) }
}
