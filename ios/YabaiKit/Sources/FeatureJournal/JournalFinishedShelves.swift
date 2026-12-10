import CoreModel

public func finishedItemsNeedingRating(_ overview: JournalPeriodOverview) -> [JournalItemSummary] {
  overview.finishedItems.filter { $0.entry?.rating == nil }
}
