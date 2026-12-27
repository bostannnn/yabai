import CoreModel
import Foundation

public struct LibraryHeader: Hashable, Sendable, ModelCopying {
  public var title: String
  public var summary: String?
  public var hasSummaryLine: Bool
  public init(title: String, summary: String? = nil, hasSummaryLine: Bool = true) {
    self.title = title
    self.summary = summary
    self.hasSummaryLine = hasSummaryLine
  }
}
internal let LibraryHeaderItemKey = "header"
public func librarySeriesSummary(
  issues: [ReadableItem], progressByItemId: ModelStringMap<ItemProgressSummary>,
  onDevice: ModelStringSet = []
) -> String? {
  if issues.isEmpty { return nil }
  let progress = issues.compactMap { progressByItemId[$0.id] }
  let read = progress.filter(\.isComplete).count
  let inProgress = progress.filter { Optional($0).readingStatus() == .IN_PROGRESS }.count
  let available = issues.count { onDevice.contains($0.id) }
  return [
    issues.count == 1 ? "1 issue" : "\(issues.count) issues", read > 0 ? "\(read) read" : nil,
    inProgress > 0 ? "\(inProgress) in progress" : nil,
    available > 0 ? "\(available) of \(issues.count) on device" : nil,
  ].compactMap { $0 }.joined(separator: " · ")
}

extension LibraryHeader {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title)
      && lhs.summary.map(textKey) == rhs.summary.map(textKey)
      && lhs.hasSummaryLine == rhs.hasSummaryLine
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.title))
    hasher.combine(self.summary.map(textKey))
    hasher.combine(self.hasSummaryLine)
  }
}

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
