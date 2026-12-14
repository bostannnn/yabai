import CoreModel

public struct LibrarySearchPanelHostModel: Hashable, Sendable {
  public let tagPool: [ReadableItem]
  public let placeholder: String
  public let results: [ReadableItem]
}
public func librarySearchPanelHostModel(
  sourceItems: [ReadableItem], visibleItems: [ReadableItem], isSeriesBrowseActive: Bool,
  query: String, contextTitle: String?, source: SourceType
) -> LibrarySearchPanelHostModel {
  LibrarySearchPanelHostModel(
    tagPool: isSeriesBrowseActive ? [] : sourceItems,
    placeholder: "Search \(contextTitle ?? source.displayName())",
    results: nonblank(query) == nil ? [] : visibleItems)
}
public struct LibrarySearchPanelHostResult: Hashable, Sendable {
  public let query: String
  public let filters: LibraryFilterState
  public let itemToOpen: ReadableItem?
}
public func librarySearchPanelHostResult(
  outcome: LibrarySearchPanelOutcome, query: String, queryAtOpen: String,
  filters: LibraryFilterState, panels: [LibraryFilterPanel]
) -> LibrarySearchPanelHostResult {
  switch outcome {
  case .Cancel: LibrarySearchPanelHostResult(query: queryAtOpen, filters: filters, itemToOpen: nil)
  case .Open(let item):
    LibrarySearchPanelHostResult(query: queryAtOpen, filters: filters, itemToOpen: item)
  case .ShowAll: LibrarySearchPanelHostResult(query: query, filters: filters, itemToOpen: nil)
  case .FilterByTag(let chip):
    LibrarySearchPanelHostResult(
      query: "",
      filters: (chip.filterPanel.map(panels.contains) == true)
        ? filters.filteringBy(chip) : filters, itemToOpen: nil)
  }
}

extension LibrarySearchPanelHostModel {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.tagPool == rhs.tagPool
      && textKey(lhs.placeholder) == textKey(rhs.placeholder)
      && lhs.results == rhs.results
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.tagPool)
    hasher.combine(textKey(self.placeholder))
    hasher.combine(self.results)
  }
}

extension LibrarySearchPanelHostResult {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.query) == textKey(rhs.query)
      && lhs.filters == rhs.filters
      && lhs.itemToOpen == rhs.itemToOpen
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.query))
    hasher.combine(self.filters)
    hasher.combine(self.itemToOpen)
  }
}
