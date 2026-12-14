import CoreModel

public enum LibraryShelfBrowserKind: String, CaseIterable, Hashable, Sendable {
  case ContinueReading, NextInSeries, RecentlyFinished
  public var title: String {
    switch self {
    case .ContinueReading: "In progress"
    case .NextInSeries: "Up next"
    case .RecentlyFinished: "Finished"
    }
  }
}
public enum LibraryShelfBrowserState: Hashable, Sendable {
  case ContinueReading(items: [ContinueReadingShelfItem])
  case NextInSeries(items: [NextInSeriesShelfItem])
  case RecentlyFinished(items: [RecentlyFinishedShelfItem])
  public var kind: LibraryShelfBrowserKind {
    switch self {
    case .ContinueReading: .ContinueReading
    case .NextInSeries: .NextInSeries
    case .RecentlyFinished: .RecentlyFinished
    }
  }
  public var books: [ReadableItem] {
    switch self {
    case .ContinueReading(let items): items.map(\.item)
    case .NextInSeries(let items): items.map(\.item)
    case .RecentlyFinished(let items): items.map(\.item)
    }
  }
  public var title: String { kind.title }
  public var count: Int { books.count }
}
extension LibraryShelvesState {
  public func browserState(_ kind: LibraryShelfBrowserKind) -> LibraryShelfBrowserState {
    switch kind {
    case .ContinueReading: .ContinueReading(items: continueReading)
    case .NextInSeries: .NextInSeries(items: nextInSeries)
    case .RecentlyFinished: .RecentlyFinished(items: recentlyFinished)
    }
  }
  internal func browserTabs(selected: LibraryShelfBrowserKind) -> [(LibraryShelfBrowserKind, Int)] {
    LibraryShelfBrowserKind.allCases.map { ($0, browserState($0).count) }.filter {
      $0.1 > 0 || $0.0 == selected
    }
  }
}
