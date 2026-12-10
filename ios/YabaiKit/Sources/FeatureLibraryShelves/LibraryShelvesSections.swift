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
internal func libraryShelfTabCounts(_ state: LibraryShelvesState, readingCardItemId: String?) -> [(
  LibraryShelfTab, Int
)] {
  var result: [(LibraryShelfTab, Int)] = []
  if state.continueReading.contains(where: { textKey($0.item.id) != readingCardItemId.map(textKey) }
  ) {
    result.append((.InProgress, state.continueReading.count))
  }
  result.append((.UpNext, state.nextInSeries.count))
  result.append((.Finished, state.recentlyFinished.count))
  return result.filter { $0.1 > 0 }
}
internal let ShelfStripItemLimit = 12
internal let ShelfPreviewItemLimit = 4
