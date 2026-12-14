import CoreModel
import Foundation

public struct LocalDocumentRecord: Sendable, Hashable {
  public var id: String
  public var uri: String
  public var displayName: String
  public var title: String
  public var format: FormatType
  public var pageCount: Int
  public var pageEntryNames: [String]
  public var coverFileName: String?
  public var coverUri: String?
  public var author: String?
  public var series: String?
  public var issueTitle: String?
  public var volume: String?
  public var issueNumber: String?
  public var epubCoverEntryName: String?
  public var addedAtEpochMillis: Int64
  public var summary: String?

  public init(id: String, uri: String, displayName: String, title: String, format: FormatType,
    pageCount: Int, pageEntryNames: [String], coverFileName: String? = nil, coverUri: String? = nil,
    author: String? = nil, series: String? = nil, issueTitle: String? = nil, volume: String? = nil,
    issueNumber: String? = nil, epubCoverEntryName: String? = nil,
    addedAtEpochMillis: Int64 = Int64(Date().timeIntervalSince1970 * 1000), summary: String? = nil) {
    self.id = id; self.uri = uri; self.displayName = displayName; self.title = title; self.format = format
    self.pageCount = pageCount; self.pageEntryNames = pageEntryNames; self.coverFileName = coverFileName
    self.coverUri = coverUri; self.author = author; self.series = series; self.issueTitle = issueTitle
    self.volume = volume; self.issueNumber = issueNumber; self.epubCoverEntryName = epubCoverEntryName
    self.addedAtEpochMillis = addedAtEpochMillis; self.summary = summary
  }
  private var textFields: [[UInt16]?] {
    [id, uri, displayName, title, coverFileName, coverUri, author, series, issueTitle, volume,
     issueNumber, epubCoverEntryName, summary].map { $0.map(textKey) }
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.textFields == rhs.textFields && lhs.format == rhs.format && lhs.pageCount == rhs.pageCount
      && lhs.pageEntryNames.map(textKey) == rhs.pageEntryNames.map(textKey)
      && lhs.addedAtEpochMillis == rhs.addedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textFields); hasher.combine(format); hasher.combine(pageCount)
    hasher.combine(pageEntryNames.map(textKey)); hasher.combine(addedAtEpochMillis)
  }
  func cacheIdentity() -> String {
    if let url = URL(string: uri), let signature = archiveFileSignature(url) {
      return "\(uri)::\(signature.size)::\(signature.modified)"
    }
    return "\(uri)::\(UNKNOWN_ARCHIVE_SIGNATURE)::\(pageCount)::\(pageEntryNames.count)"
  }
}
let UNKNOWN_ARCHIVE_SIGNATURE = "unknown"
func archiveFileSignature(_ url: URL) -> (size: Int64, modified: Int64)? {
  guard url.isFileURL, let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
    attributes[.type] as? FileAttributeType == .typeRegular,
    let size = attributes[.size] as? NSNumber, let date = attributes[.modificationDate] as? Date else { return nil }
  return (size.int64Value, Int64(date.timeIntervalSince1970 * 1000))
}

/// Suitable for `sorted(by:)`; equal token lists retain the input order.
public func NaturalPageOrderComparator(_ left: String, _ right: String) -> Bool {
  let a = naturalSortTokens(left), b = naturalSortTokens(right)
  for (left, right) in zip(a, b) {
    switch (left, right) {
    case let (.number(a), .number(b)): if a != b { return a < b }
    case let (.text(a), .text(b)): if !textEquals(a, b) { return textLess(a, b) }
    case (.number, .text): return true
    case (.text, .number): return false
    }
  }
  return a.count < b.count
}
private enum NaturalSortToken { case text(String), number(Int64) }
private func naturalSortTokens(_ value: String) -> [NaturalSortToken] {
  let units = Array(rootLower(value).utf16)
  var tokens: [NaturalSortToken] = [], start = 0
  while start < units.count {
    let digit = (48...57).contains(units[start])
    var end = start + 1
    while end < units.count && (48...57).contains(units[end]) == digit { end += 1 }
    let token = String(decoding: units[start..<end], as: UTF16.self)
    if digit, let number = Int64(token) { tokens.append(.number(number)) }
    else { tokens.append(.text(token)) }
    start = end
  }
  return tokens
}
private let comicPageImageExtensions: ModelStringSet = ["jpg", "jpeg", "png", "webp", "gif", "avif", "bmp", "heic", "heif"]
extension String {
  public func isImageEntryName() -> Bool {
    let segments = replacingOccurrences(of: "\\", with: "/", options: .literal).split(separator: "/")
    guard let last = segments.last, last.utf16.first != 46,
      !segments.contains(where: { textEquals(rootLower(String($0)), "__macosx") }) else { return false }
    guard let dot = last.range(of: ".", options: [.literal, .backwards]) else { return false }
    return comicPageImageExtensions.contains(rootLower(String(last[dot.upperBound...])))
  }
}
