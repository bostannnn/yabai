import CoreModel
import Foundation

public struct ItemProgressSummary: Hashable, Sendable, ModelCopying {
  public var label: String
  public var fraction: Float
  public var currentPage: Int?
  public var pageCount: Int?
  public var lastReadAtEpochMillis: Int64
  public var isFinished: Bool
  public var chapter: Int?
  public var chapterCount: Int?
  public var chapterTitle: String?
  public var chapterStarts: [Float]
  public init(
    label: String, fraction: Float, currentPage: Int? = nil, pageCount: Int? = nil,
    lastReadAtEpochMillis: Int64 = 0, isFinished: Bool = false, chapter: Int? = nil,
    chapterCount: Int? = nil, chapterTitle: String? = nil, chapterStarts: [Float] = []
  ) {
    self.label = label
    self.fraction = fraction
    self.currentPage = currentPage
    self.pageCount = pageCount
    self.lastReadAtEpochMillis = lastReadAtEpochMillis
    self.isFinished = isFinished
    self.chapter = chapter
    self.chapterCount = chapterCount
    self.chapterTitle = chapterTitle
    self.chapterStarts = chapterStarts
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.label) == textKey(rhs.label)
      && (lhs.fraction.isNaN ? Float.nan.bitPattern : lhs.fraction.bitPattern)
        == (rhs.fraction.isNaN ? Float.nan.bitPattern : rhs.fraction.bitPattern)
      && lhs.currentPage == rhs.currentPage && lhs.pageCount == rhs.pageCount
      && lhs.lastReadAtEpochMillis == rhs.lastReadAtEpochMillis && lhs.isFinished == rhs.isFinished
      && lhs.chapter == rhs.chapter && lhs.chapterCount == rhs.chapterCount
      && lhs.chapterTitle.map(textKey) == rhs.chapterTitle.map(textKey)
      && lhs.chapterStarts.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
        == rhs.chapterStarts.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern }
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(label))
    hasher.combine((fraction.isNaN ? Float.nan.bitPattern : fraction.bitPattern))
    hasher.combine(currentPage)
    hasher.combine(pageCount)
    hasher.combine(lastReadAtEpochMillis)
    hasher.combine(isFinished)
    hasher.combine(chapter)
    hasher.combine(chapterCount)
    hasher.combine(chapterTitle.map(textKey))
    hasher.combine(chapterStarts.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern })
  }
}

extension ItemProgressSummary {
  public var percentLabel: String {
    get throws { "\(try roundedProgress(clamped(fraction, 0, 1) * 100))%" }
  }
  public var pageProgressLabel: String? {
    get throws {
      guard let count = pageCount, count > 0 else { return nil }
      let page =
        try currentPage
        ?? clamped(roundedProgress(clamped(fraction, 0, 1) * Float(count)), 1, count)
      return "\(clamped(page, 1, count))/\(count)"
    }
  }
  public var detailLabel: String {
    get throws { try [percentLabel, pageProgressLabel].compactMap { $0 }.joined(separator: " · ") }
  }
  public var isJustStarted: Bool {
    !isFinished && fraction < 0.999
      && (fraction < 0.01 || (currentPage == 1 && (pageCount ?? 0) > 1))
  }
  public var tileLabel: String? {
    get throws {
      if isFinished || fraction >= 0.999 { return nil }
      return try isJustStarted ? "Just started" : percentLabel
    }
  }
  public var tileBarFraction: Float? {
    get throws { try tileLabel != nil && !isJustStarted ? fraction : nil }
  }
}
internal enum LibraryNumberError: Error { case notANumber, invalidRange }
// Kotlin Float.roundToInt: ties toward positive infinity, saturated at Int32's bounds; NaN throws.
internal func roundedProgress(_ value: Float) throws -> Int {
  guard !value.isNaN else { throw LibraryNumberError.notANumber }
  if value >= Float(Int32.max) { return Int(Int32.max) }
  if value <= Float(Int32.min) { return Int(Int32.min) }
  return Int(floor(Double(value) + 0.5))
}
public enum LibraryViewMode: CaseIterable, Hashable, Sendable { case Grid }
extension LibraryViewMode { internal var label: String { "Grid" } }
internal func itemPrimaryText(item: ReadableItem) -> String { item.libraryPrimaryText() }
internal func itemSecondaryText(item: ReadableItem) -> String? { item.librarySecondaryText() }
internal func itemSeriesBrowsePrimaryText(item: ReadableItem) -> String {
  itemIssueBrowsePrimaryText(item, includeSeries: false)
}
internal func itemMixedIssueBrowsePrimaryText(item: ReadableItem) -> String {
  itemIssueBrowsePrimaryText(item, includeSeries: true)
}
private func itemIssueBrowsePrimaryText(_ item: ReadableItem, includeSeries: Bool) -> String {
  guard item.kind == .COMIC, let metadata = item.comicMetadata else {
    return itemPrimaryText(item: item)
  }
  let series = metadata.series.flatMap { nonblank(trimmed($0)) }
  let issueNumber = metadata.issueNumber.flatMap { nonblank(trimmed($0)) }
  let issueNumberLabel =
    metadata.volumeNumber().map(comicVolumeLabel) ?? issueNumber.map { "Issue \($0)" }
  func cleaned(_ title: String?) -> String? {
    title.flatMap {
      nonblank(withoutIssueNumberPrefix(withoutSeriesPrefix($0, series), issueNumber))
    }
  }
  let issueTitle = cleaned(metadata.ownIssueTitle()).flatMap { title -> String? in
    if let series, caseInsensitiveCompare(title, series) == 0 { return nil }
    if let issueNumberLabel, caseInsensitiveCompare(title, issueNumberLabel) == 0 { return nil }
    return title
  }
  let fallback = nonblank(trimmed(item.title)).flatMap {
    isGeneratedComicVolumeTitle($0) ? nil : $0
  }
  let fallbackTitle = cleaned(fallback).flatMap { title -> String? in
    if let series, caseInsensitiveCompare(title, series) == 0 { return nil }
    return title
  }
  let title = issueTitle ?? fallbackTitle
  let label = distinctBy([includeSeries ? series : nil, issueNumberLabel, title].compactMap { $0 })
  { textKey(rootLower($0)) }.joined(separator: " - ")
  return nonblank(label) ?? title ?? itemPrimaryText(item: item)
}
private func withoutSeriesPrefix(_ text: String, _ series: String?) -> String {
  guard let series = nonblank(series), text.utf16.count >= series.utf16.count,
    caseInsensitiveCompare(
      String(decoding: text.utf16.prefix(series.utf16.count), as: UTF16.self), series) == 0
  else { return text }
  let rest = trimmed(String(decoding: text.utf16.dropFirst(series.utf16.count), as: UTF16.self))
  return trimmed(
    String(decoding: rest.utf16.drop { [45, 58, 46, 35].contains($0) }, as: UTF16.self))
}
private func withoutIssueNumberPrefix(_ text: String, _ issueNumber: String?) -> String {
  guard let number = issueNumber.flatMap({ nonblank(trimmed($0)) }) else { return text }
  let escaped = NSRegularExpression.escapedPattern(for: number)
  var result = text
  for pattern in ["(?i)^issue\\s+#?\(escaped)\\b\\s*[-:.\\s]*", "^#?\(escaped)\\b\\s*[-:.\\s]*"] {
    if let regex = try? NSRegularExpression(pattern: pattern),
      let match = regex.firstMatch(
        in: result, range: NSRange(location: 0, length: result.utf16.count))
    {
      result = (result as NSString).replacingCharacters(in: match.range, with: "")
    }
    result = trimmed(result)
  }
  return result
}
extension LibrarySortMode {
  internal var label: String {
    switch self {
    case .DATE_ADDED: "Date added"
    case .LAST_READ: "Last read"
    case .AUTHOR: "Author"
    case .TITLE: "Title"
    case .SERIES: "Series"
    case .ISSUE_COUNT: "Number of issues"
    case .PAGES: "Pages"
    }
  }
  internal var usesAlphabetRail: Bool { [.AUTHOR, .TITLE, .SERIES].contains(self) }
}
extension LibraryFileLocation {
  internal var label: String { self == .SERVER ? "Server" : "Local" }
}
extension LibraryReadingStatus {
  internal var label: String {
    switch self {
    case .NOT_STARTED: "Not started"
    case .IN_PROGRESS: "In progress"
    case .FINISHED: "Finished"
    }
  }
}
extension ReadableItem {
  internal func sortFilterLetter(sortMode: LibrarySortMode) -> String? {
    libraryAlphabetKey(sortMode)?.filterLetter { $0 }
  }
}
extension String {
  internal func filterLetter(letterKey: (String) -> String) -> String? {
    guard let first = trimmed(letterKey(self)).utf16.first else { return nil }
    guard let scalar = UnicodeScalar(first), CharacterSet.letters.contains(scalar) else {
      return "#"
    }
    let upper = rootUpper(String(scalar))
    return upper.utf16.count == 1 ? upper : String(scalar)
  }
}
extension ModelOrderedSet {
  internal func toggle(_ value: Element) -> Self {
    var result = self
    if contains(value) { result.remove(value) } else { result.insert(value) }
    return result
  }
}
extension ModelStringSet {
  internal func toggle(_ value: String) -> Self {
    var result = self
    if contains(value) { result.remove(value) } else { result.insert(value) }
    return result
  }
}
