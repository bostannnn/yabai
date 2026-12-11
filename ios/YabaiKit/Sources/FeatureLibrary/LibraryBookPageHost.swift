import CoreModel

public struct LibraryBookPageHostModel: Hashable, Sendable {
  public let item: ReadableItem
  public let relatedPool: [ReadableItem]
  public let seriesContainer: ReadableItem?
}
public func libraryBookPageHostModel(
  itemId: String, sourceItems: [ReadableItem], items: [ReadableItem], shelfItems: [ReadableItem]
) -> LibraryBookPageHostModel? {
  guard
    let item = sourceItems.first(where: { textEquals($0.id, itemId) }) ?? items.first(where: {
      textEquals($0.id, itemId)
    }) ?? shelfItems.first(where: { textEquals($0.id, itemId) })
  else { return nil }
  let pool = distinctBy((sourceItems + items).filter { $0.sourceType == item.sourceType }) {
    textKey($0.id)
  }
  let id =
    (item.sourceType == .KAVITA ? item.seriesGroupKey() : nil).flatMap { try? seriesContainerId(sourceType: .KAVITA, seriesKey: $0) }
    ?? (item.sourceType == .STUMP ? item.seriesGroupKey() : nil).flatMap { try? seriesContainerId(sourceType: .STUMP, seriesKey: $0) }
  let container = id.flatMap { id in sourceItems.first { textEquals($0.id, id) } }
  return LibraryBookPageHostModel(item: item, relatedPool: pool, seriesContainer: container)
}
public func libraryBookPageTagFilter(
  chip: LibraryBrowseChip, filters: LibraryFilterState, panels: [LibraryFilterPanel]
) -> LibraryFilterState? {
  (chip.filterPanel.map(panels.contains) == true) ? filters.filteringBy(chip) : nil
}
public enum LibraryBookPageSeriesAction: Hashable, Sendable {
  case open(ReadableItem)
  case filter(LibraryFilterState)
}
public func libraryBookPageSeriesAction(
  book: ReadableItem, seriesContainer: ReadableItem?, filters: LibraryFilterState,
  panels: [LibraryFilterPanel], isSeriesBrowseActive: Bool
) -> LibraryBookPageSeriesAction? {
  if let seriesContainer { return .open(seriesContainer) }
  if panels.contains(.Series), !isSeriesBrowseActive, let series = book.facetMetadata().series.first
  {
    return .filter(filters.copy { $0.series = [series] })
  }
  return nil
}
