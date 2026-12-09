import CoreModel
import Synchronization

internal enum LibraryScrollRestoreStep: Hashable, Sendable {
  case ScrollToSaved, Wait, LoadMore, GiveUp
}
internal func libraryScrollRestoreStep(
  saved: LibraryScrollPosition, gridItemCount: Int, isLoading: Bool, canLoadMore: Bool
) -> LibraryScrollRestoreStep {
  if gridItemCount > saved.index { return .ScrollToSaved }
  if isLoading { return .Wait }
  return canLoadMore ? .LoadMore : .GiveUp
}
internal func libraryStartScrollPosition(
  saved: LibraryScrollPosition, picksChanged: Bool, resultsRowIndex: Int
) -> LibraryScrollPosition {
  picksChanged && saved.index < resultsRowIndex
    ? LibraryScrollPosition(index: resultsRowIndex, offset: 0) : saved
}
internal final class LibraryContextPicks: Sendable {
  private let state = Mutex<(key: String?, picks: LibraryFilterState?)>((nil, nil))
  func changedFor(contextKey: String, filters: LibraryFilterState) -> Bool {
    state.withLock { state in
      state.key != nil && state.key.map { !textEquals($0, contextKey) } == true
        && state.picks != filters
    }
  }
  func record(contextKey: String, filters: LibraryFilterState) {
    state.withLock { state in
      if state.key.map({ textEquals($0, contextKey) }) == true { return }
      state = (contextKey, filters)
    }
  }
}
