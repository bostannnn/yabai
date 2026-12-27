import CoreModel
import FeatureReaderCore

/// The root page waits here for the entire visit, including time spent on another tab.
public struct LibraryFiltersAside: Hashable, Sendable {
  public let source: SourceType
  public let seriesKey: String
  public let filters: LibraryFilterState
  public let searchQuery: String
  var suspendedFilters: LibraryFilterState?

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.source == rhs.source && textEquals(lhs.seriesKey, rhs.seriesKey)
      && lhs.filters == rhs.filters && textEquals(lhs.searchQuery, rhs.searchQuery)
      && lhs.suspendedFilters == rhs.suspendedFilters
  }

  public func hash(into hasher: inout Hasher) {
    hasher.combine(source)
    hasher.combine(textKey(seriesKey))
    hasher.combine(filters)
    hasher.combine(textKey(searchQuery))
    hasher.combine(suspendedFilters)
  }
}

extension AppUiState {
  func openedFromList(_ series: ReadableItem) -> Self {
    guard let key = series.remoteId else { return self }
    var next = self
    next.topLevel = .Library
    next.selectedSource = series.sourceType
    next.selectedItemId = nil
    next.activeReader = nil
    next.selectedReaderOpenMode = .Default
    next.selectedReaderItem = nil
    next.readerCompletionState = nil
    next.readerListContext = nil
    next.selectedSeriesKeys = [series.sourceType: key]
    return next
  }

  func withSeriesFiltersApart() -> Self {
    let source = selectedSource
    guard isSeriesBrowseActive, let key = selectedSeriesKeys[source] else { return withFiltersBack() }
    if let aside = libraryFiltersAside, aside.source == source, textEquals(aside.seriesKey, key) {
      return self
    }
    var root = withFiltersBack()
    root.libraryFiltersAside = .init(
      source: source, seriesKey: key, filters: root.selectedLibraryFilters,
      searchQuery: root.selectedLibrarySearchQuery, suspendedFilters: root.suspendedFilters[source])
    root.libraryFiltersBySource[source] = nil
    root.librarySearchQueriesBySource[source] = nil
    root.suspendedFilters[source] = nil
    return root
  }

  package func ownLibraryFilters(_ source: SourceType) -> LibraryFilterState {
    if let aside = libraryFiltersAside, aside.source == source { return aside.filters }
    return libraryFiltersBySource[source] ?? .init()
  }

  package func withFiltersBack() -> Self {
    guard let aside = libraryFiltersAside else { return self }
    var next = self
    next.libraryFiltersBySource[aside.source] = aside.filters.isEmpty ? nil : aside.filters
    next.librarySearchQueriesBySource[aside.source] = aside.searchQuery.isEmpty ? nil : aside.searchQuery
    next.suspendedFilters[aside.source] = aside.suspendedFilters
    next.libraryFiltersAside = nil
    return next
  }
}
