import CoreModel
import Foundation

public enum LibrarySeriesOrder: Hashable, Sendable {
  case UnreadFirst, Number
  public var mode: LibrarySortMode { self == .UnreadFirst ? .LAST_READ : .SERIES }
}

public enum LibrarySeriesKind: String, Hashable, Sendable {
  case Issues, Volumes, Books
  public var plural: String { rawValue }
  public var singular: String {
    switch self {
    case .Issues: "issue"
    case .Volumes: "volume"
    case .Books: "book"
    }
  }
}

public func librarySeriesKind(issues: [ReadableItem]) -> LibrarySeriesKind {
  if issues.first?.kind == .BOOK { return .Books }
  return issues.contains { $0.comicMetadata?.volumeNumber() != nil } ? .Volumes : .Issues
}

extension LibrarySeriesKind {
  func heading(title: String, beside: Bool, count: Int?) -> LibraryGridHeading {
    .init(title: beside || self == .Books ? title : plural,
          count: count.map { libraryIntegerLabel($0, locale: .current) })
  }

  func sortOptions(unreadFirst: Bool) -> [LibraryBrowseOption] {
    [
      .init(id: LibrarySeriesOrder.UnreadFirst.mode.rawValue, label: "Unread first", selected: unreadFirst),
      .init(id: LibrarySeriesOrder.Number.mode.rawValue,
            label: self == .Volumes ? "Volume order" : "Issue order", selected: !unreadFirst),
    ]
  }
}
