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
    if let progress = progressByItemId[issue.id], Optional(progress).readingStatus() == .IN_PROGRESS,
      lastRead == nil || progress.lastReadAtEpochMillis > (lastRead ?? 0)
    {
      reading = issue
      lastRead = progress.lastReadAtEpochMillis
    }
  }
  if let reading { return LibrarySeriesNext(item: reading, inProgress: true) }
  guard let lastFinished = issues.lastIndex(where: { progressByItemId[$0.id]?.isComplete == true }) else { return nil }
  return issues.dropFirst(lastFinished + 1).first { progressByItemId[$0.id]?.isComplete != true }
    .map { LibrarySeriesNext(item: $0, inProgress: false) }
}

/// An untouched series still has a front cover. After the last issue, fill gaps before rereading.
public func librarySeriesFront(
  issues: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>
) -> ReadableItem? {
  librarySeriesNextIssue(issues: issues, progressByItemId: progressByItemId)?.item
    ?? issues.first { progressByItemId[$0.id]?.isComplete != true }
    ?? issues.first
}

public struct LibrarySeriesStack: Hashable, Sendable {
  public let front: ReadableItem
  public let behind: [ReadableItem]
  public init(front: ReadableItem, behind: [ReadableItem]) {
    self.front = front
    self.behind = behind
  }
}

public func librarySeriesStack(
  issues: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>
) -> LibrarySeriesStack? {
  guard issues.count >= 2,
    let front = librarySeriesFront(issues: issues, progressByItemId: progressByItemId),
    let index = issues.firstIndex(of: front) else { return nil }
  return .init(front: front, behind: Array(issues.dropFirst(index + 1).prefix(2)))
}
