import CoreModel

internal enum LibraryShelfTab: String, CaseIterable, Hashable, Sendable {
  case InProgress, UpNext, Finished
  var label: String { browserKind.title }
  var browserKind: LibraryShelfBrowserKind {
    switch self {
    case .InProgress: .ContinueReading
    case .UpNext: .NextInSeries
    case .Finished: .RecentlyFinished
    }
  }
}
internal func libraryShelfTabCounts(_ state: LibraryShelvesState) -> [(LibraryShelfTab, Int)] {
  // User choice (2026-12-13): show In progress even when the reading card is its only book.
  let counts: [(LibraryShelfTab, Int)] = [
    (.InProgress, state.continueReading.count),
    (.UpNext, state.nextInSeries.count),
    (.Finished, state.recentlyFinished.count),
  ]
  return counts.filter { $0.1 > 0 }
}
internal let ShelfStripItemLimit = 12
internal let ShelfPreviewItemLimit = 4
