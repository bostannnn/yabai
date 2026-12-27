import CoreModel
import FeatureLibrary
import Foundation

public func listFilterPanels(_ books: [UserListBook]) -> [LibraryFilterPanel] {
  let offered = Set(
    books.compactMap { $0.item?.sourceType }.flatMap { availableLibraryFilterPanels($0) })
  return AllLibraryFilterPanels.filter(offered.contains)
}
public enum UserListPageDefaults {
  public static let badgeAlpha: Float = 0.62
  public static let ringBackdropAlpha: Float = 0.25
}
extension UserListBook {
  public func seriesRowLine(everyBookIsRead: Bool = false) throws -> String {
    if isMissing { return "Not in your library" }
    let issues = item?.issueCount.map { $0 == 1 ? "1 issue" : "\($0) issues" }
    let reading: String? =
      try everyBookIsRead ? nil : isFinished ? "Finished" : begun ? progress?.percentLabel : nil
    let line = [issues, reading].compactMap { $0 }.joined(separator: " · ")
    return line.isEmpty ? "Series" : line
  }
  public func rowLine(showSource: Bool, everyBookIsRead: Bool = false) throws -> String {
    if isMissing { return "Not in your library" }
    guard let book = item else { return entry.title }
    let primary = book.libraryPrimaryText()
    let title = book.libraryBookTitle()
    let context = textEquals(primary, title) ? entry.secondaryText : primary
    let reading: String? =
      try everyBookIsRead ? nil : isFinished
      ? "Finished"
      : begun ? progress?.pageLine() ?? progress?.percentLabel : nil
    let line = [context, reading, showSource ? book.sourceType.displayName() : nil].compactMap {
      $0
    }.joined(separator: " · ")
    return line.isEmpty ? book.format.rawValue : line
  }
}
extension Array where Element == UserListBook {
  public func seriesSummaryLine() -> String {
    let series = "\(count) series"
    let issues = reduce(0) { $0 + ($1.item?.issueCount ?? 0) }
    return issues > 0 ? "\(series) · \(issues) issues" : series
  }
}
extension UserList {
  public func headerCaption(_ books: [UserListBook]) -> String {
    switch kind {
    case .Stalled, .Finished: return "Updates itself · every source"
    case .Smart: return "Smart list · updates itself"
    case .ServerMagicShelf:
      return "\(server?.sourceType.displayName() ?? "") magic shelf · updates itself"
    case .WantToRead: return "Built in · on this device"
    case .ServerShelf, .ServerReadingList, .ServerCollection:
      let noun =
        kind == .ServerShelf ? "shelf" : kind == .ServerCollection ? "collection" : "reading list"
      return
        "\(server?.sourceType.displayName() ?? "") \(noun) · \(isEditable ? "on the server" : "someone else's, read-only")"
    case .User:
      if books.contains(where: { $0.entry.itemId.hasPrefix("cbl:") }) { return "Your list · Imported" }
      let sources = distinctText(books.map { $0.entry.sourceType.displayName() })
      if sources.isEmpty { return "Your list · on this device" }
      if sources.count == 1 { return "Your list · \(sources[0])" }
      return "Your list · \(sources.dropLast().joined(separator: ", ")) and \(sources.last ?? "")"
    }
  }
}
extension ItemProgressSummary {
  public func pageLine() throws -> String? {
    guard let page = try pageNumber(), let count = pageCount else { return nil }
    return "Page \(page) of \(count)"
  }
  fileprivate func pageNumber() throws -> Int? {
    guard let count = pageCount, count > 0 else { return nil }
    if currentPage == nil && fraction.isNaN {
      throw ListsError.illegalArgument("Cannot round NaN value.")
    }
    return clamped(
      currentPage
        ?? kotlinInt(
          Double((clamped(fraction, 0, 1) * Float(count)).rounded(.toNearestOrAwayFromZero))), 1,
      count)
  }
}
extension UserListBook {
  var begun: Bool { progress.readingStatus() == .IN_PROGRESS }

  var resumeLabel: String {
    guard begun, let progress else { return "Read next" }
    let page = (try? progress.pageNumber()) ?? progress.currentPage
    guard let page, page > 0 else { return "Continue" }
    return "Continue · page \(page)"
  }
}
extension ListRules {
  public func pills() -> [String] {
    rules.map { $0.pill() }
      + groups.filter { !$0.rules.isEmpty }.map {
        ($0.matchAll ? "All of: " : "Any of: ")
          + $0.rules.map { $0.pill() }.joined(separator: " · ")
      }
  }
}
