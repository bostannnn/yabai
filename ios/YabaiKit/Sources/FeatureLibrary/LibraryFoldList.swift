import CoreModel

public struct LibraryInProgress: Hashable, Sendable {
  public let count: Int
  public let shown: Bool
  public let filters: LibraryFilterState
}

public func libraryInProgress(
  source: SourceType, filters: LibraryFilterState,
  viewCounts: ModelOrderedMap<LibraryView, Int>, onPile: Int
) -> LibraryInProgress? {
  let shown = filters.libraryView(source) == .InProgress
  let count = viewCounts[.InProgress] ?? onPile
  guard shown || count >= 2 else { return nil }
  return LibraryInProgress(
    count: count, shown: shown, filters: filters.withView(shown ? .All : .InProgress, source: source))
}

let libraryFoldListRow = 1

public func libraryFoldStart(
  saved: LibraryScrollPosition, before: LibraryScrollPosition?, startsUp: Bool
) -> LibraryScrollPosition {
  if saved.index >= libraryFoldListRow { return saved }
  let up = LibraryScrollPosition(index: libraryFoldListRow)
  if let before { return before.index > 0 ? up : LibraryScrollPosition(offset: before.offset) }
  return startsUp ? up : saved
}
