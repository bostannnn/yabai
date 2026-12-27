import CoreModel
import FeatureLibrary
import FeatureReaderCore

public enum LibraryProgressError: Error { case invalidPercentage }

public func buildProgressSummaries(
  items: [ReadableItem], progressByItemId: ModelStringMap<ReaderProgressSnapshot>,
  sessionByItemId: ModelStringMap<ReaderSessionSnapshot>,
  localPageCountProvider: (ReadableItem) -> Int
) throws -> ModelStringMap<ItemProgressSummary> {
  try items.associateNotNull { item in
    guard var progress = progressByItemId[item.id], !progress.isExplicitUnreadReset else {
      return nil
    }
    let session = sessionByItemId[item.id]
    let count = session?.pageCount.flatMap { $0 > 0 ? $0 : nil }
    let comic = item.format.isComicReaderFormat()
    if comic && item.sourceType != .LOCAL && progress.percent == 1 { progress.isFinished = true }
    let summary: ItemProgressSummary?
    switch progress.locatorType {
    case .PAGE:
      let pageCount =
        count ?? item.pageCount
        ?? (comic ? localPageCountProvider(item) : 0)
      guard let index = progress.page ?? (progress.isFinished ? max(0, pageCount &- 1) : nil) else {
        return nil
      }
      summary = buildItemProgressSummary(
        pageIndex: index, pageCount: pageCount, isFinished: progress.isFinished, comic: comic,
        lastReadAtEpochMillis: progress.updatedAtEpochMillis)
    case .PERCENT:
      summary = try buildPercentProgressSummary(progress, count)
    case .CFI:
      summary = buildSavedLocationProgressSummary(progress, count)
    }
    guard var result = summary else { return nil }
    if let chapter = session?.chapterPosition {
      result.chapter = result.isFinished ? nil : chapter.index
      result.chapterCount = chapter.count
      result.chapterTitle = result.isFinished ? nil : chapter.title
      result.chapterStarts = chapter.starts
    }
    return (item.id, result)
  }
}

func buildItemProgressSummary(
  pageIndex: Int, pageCount: Int, isFinished: Bool = false, comic: Bool = false, lastReadAtEpochMillis: Int64 = 0
) -> ItemProgressSummary? {
  guard pageCount > 0 else {
    return isFinished
      ? ItemProgressSummary(
        label: "Finished", fraction: 1, lastReadAtEpochMillis: lastReadAtEpochMillis,
        isFinished: true) : nil
  }
  let page = min(max(0, pageIndex), pageCount - 1) + 1
  return ItemProgressSummary(
    label: isFinished ? "Finished" : "Resume on page \(page) of \(pageCount)",
    fraction: isFinished ? 1 : min(comic ? 0.99 : 1, Float(page) / Float(pageCount)),
    currentPage: isFinished ? pageCount : page,
    pageCount: pageCount, lastReadAtEpochMillis: lastReadAtEpochMillis, isFinished: isFinished)
}

private func buildPercentProgressSummary(_ progress: ReaderProgressSnapshot, _ count: Int?)
  throws -> ItemProgressSummary?
{
  guard let percent = progress.isFinished ? 1.0 : progress.percent else { return nil }
  // Kotlin's roundToInt throws for NaN. Converting that value directly would trap in Swift.
  guard !percent.isNaN else { throw LibraryProgressError.invalidPercentage }
  let fraction = min(max(percent, 0), 1)
  let label = progress.isFinished ? "Finished" : "Resume at \(Int((fraction * 100).rounded()))%"
  return ItemProgressSummary(
    label: label, fraction: Float(fraction), pageCount: count,
    lastReadAtEpochMillis: progress.updatedAtEpochMillis, isFinished: progress.isFinished)
}

private func buildSavedLocationProgressSummary(_ progress: ReaderProgressSnapshot, _ count: Int?)
  -> ItemProgressSummary
{
  ItemProgressSummary(
    label: progress.isFinished ? "Finished" : "Resume from saved location",
    fraction: progress.isFinished ? 1 : Float(min(max(progress.percent ?? 0, 0), 1)),
    currentPage: progress.isFinished ? count : progress.page.flatMap { $0 > 0 ? $0 : nil },
    pageCount: count, lastReadAtEpochMillis: progress.updatedAtEpochMillis,
    isFinished: progress.isFinished)
}
