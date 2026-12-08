import CoreModel
import Foundation

public struct ReaderProgressSnapshot: Hashable, Sendable {
  public var itemId: String
  public var locatorType: LocatorType
  public var page: Int?
  public var cfi: String?
  public var percent: Double?
  public var isFinished: Bool
  public var isExplicitUnreadReset: Bool
  public var syncState: SyncState
  public var updatedAtEpochMillis: Int64
  public init(
    itemId: String, locatorType: LocatorType, page: Int? = nil, cfi: String? = nil,
    percent: Double? = nil, isFinished: Bool = false, isExplicitUnreadReset: Bool = false,
    syncState: SyncState = .CLEAN, updatedAtEpochMillis: Int64 = currentEpochMillis()
  ) {
    self.itemId = itemId
    self.locatorType = locatorType
    self.page = page
    self.cfi = cfi
    self.percent = percent
    self.isFinished = isFinished
    self.isExplicitUnreadReset = isExplicitUnreadReset
    self.syncState = syncState
    self.updatedAtEpochMillis = updatedAtEpochMillis
  }
}
public struct ReaderSessionSnapshot: Hashable, Sendable {
  public var itemId: String
  public var pageCount: Int?
  public var preferences: ModelStringMap<String>
  public init(itemId: String, pageCount: Int? = nil, preferences: ModelStringMap<String> = [:]) {
    self.itemId = itemId
    self.pageCount = pageCount
    self.preferences = preferences
  }
  public var chapterPosition: ReaderChapterPosition? {
    guard let chapter = preferences[ReaderSessionChapterKey] else { return nil }
    let parts = chapter.split(separator: "/", omittingEmptySubsequences: false)
    guard parts.count == 2, let index = kotlinIntOrNull(String(parts[0])),
      let count = kotlinIntOrNull(String(parts[1])), count > 0, index >= 1, index <= count
    else { return nil }
    let starts = (preferences[ReaderSessionChapterStartsKey] ?? "").split(
      separator: ",", omittingEmptySubsequences: false
    )
    .compactMap { readerFloatOrNull(String($0)) }
    let validStarts =
      starts.count == count && zip(starts, starts.dropFirst()).allSatisfy { $0 < $1 }
    return ReaderChapterPosition(
      index: index, count: count,
      title: nonblank(preferences[ReaderSessionChapterTitleKey]), starts: validStarts ? starts : [])
  }
}
public struct ReaderChapterPosition: Hashable, Sendable {
  public var index: Int
  public var count: Int
  public var title: String?
  public var starts: [Float]
  public init(index: Int, count: Int, title: String? = nil, starts: [Float] = []) {
    self.index = index
    self.count = count
    self.title = title
    self.starts = starts
  }
}
public let ReaderSessionChapterKey = "reader.chapter"
public let ReaderSessionChapterTitleKey = "reader.chapterTitle"
public let ReaderSessionChapterStartsKey = "reader.chapterStarts"
public func readerSessionChapterPreferences(position: ReaderChapterPosition?) -> ModelStringMap<
  String
> {
  [
    ReaderSessionChapterKey: position.map { "\($0.index)/\($0.count)" } ?? "",
    ReaderSessionChapterTitleKey: position?.title ?? "",
    ReaderSessionChapterStartsKey: (position?.starts ?? []).map(readerFourDecimals).joined(
      separator: ","),
  ]
}
func readerFourDecimals(_ value: Float) -> String {
  if value.isNaN { return "NaN" }
  if value.isInfinite { return value.sign == .minus ? "-Infinity" : "Infinity" }
  let negative = value.sign == .minus
  // Java's Formatter promotes a Float to Double and rounds that value half-up (review P2).
  var decimal = Decimal(string: String(abs(Double(value))), locale: Locale(identifier: "en_US_POSIX")) ?? 0
  var rounded = Decimal()
  NSDecimalRound(&rounded, &decimal, 4, .plain)
  let parts = NSDecimalNumber(decimal: rounded).stringValue.split(
    separator: ".", omittingEmptySubsequences: false)
  let whole = parts.first.map(String.init) ?? "0"
  let fraction = parts.dropFirst().first.map(String.init) ?? ""
  return (negative ? "-" : "") + whole + "." + fraction
    + String(repeating: "0", count: max(4 - fraction.count, 0))
}
private func readerFloatOrNull(_ value: String) -> Float? {
  // Java floating parsing trims ASCII <= U+0020 and accepts a floating suffix.
  let text = value.trimmingCharacters(in: CharacterSet(charactersIn: "\u{0}"..."\u{20}"))
  if ["NaN", "+NaN", "-NaN"].contains(text) { return .nan }
  if text == "Infinity" || text == "+Infinity" { return .infinity }
  if text == "-Infinity" { return -.infinity }
  guard
    regexGroups(
      "^[+-]?(?:(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?|0[xX](?:[0-9a-fA-F]+(?:\\.[0-9a-fA-F]*)?|\\.[0-9a-fA-F]+)[pP][+-]?[0-9]+)[fFdD]?$",
      text) != nil
  else { return nil }
  let stripped = text.last.map { "fFdD".contains($0) } == true ? String(text.dropLast()) : text
  return Float(stripped)
}
public struct ReaderLocator: Hashable, Sendable {
  public var locatorType: LocatorType
  public var page: Int?
  public var cfi: String?
  public var percent: Double?
  public init(
    locatorType: LocatorType, page: Int? = nil, cfi: String? = nil, percent: Double? = nil
  ) {
    self.locatorType = locatorType
    self.page = page
    self.cfi = cfi
    self.percent = percent
  }
}
public protocol ReaderSessionStore: Sendable {
  var isHydratedFlow: CurrentValueFlow<Bool> { get }
  var progressByItemIdFlow: CurrentValueFlow<ModelStringMap<ReaderProgressSnapshot>> { get }
  var sessionByItemIdFlow: CurrentValueFlow<ModelStringMap<ReaderSessionSnapshot>> { get }
  func getProgress(item: ReadableItem) -> ReaderProgressSnapshot?
  func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64)
  func replaceProgressIfCurrent(
    expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?
  ) async throws -> Bool
  func flushPendingWrites() async throws
  func requestFlushPendingWrites()
  func getSession(item: ReadableItem) -> ReaderSessionSnapshot?
  func updateSession(itemId: String, pageCount: Int?, preferences: ModelStringMap<String>)
  func replaceSession(itemId: String, replacement: ReaderSessionSnapshot?)
  func clearProgress(itemId: String)
  func clearItem(itemId: String)
  func restoreItem(itemId: String)
}
extension ReaderSessionStore {
  // The optional timestamp makes this a distinct overload, forwarding to the required implementation.
  public func saveProgress(
    item: ReadableItem, locator: ReaderLocator, isFinished: Bool = false,
    isExplicitUnreadReset: Bool = false, syncState: SyncState = .CLEAN,
    pageCount: Int? = nil, updatedAtEpochMillis: Int64? = nil
  ) {
    saveProgress(
      item: item, locator: locator, isFinished: isFinished,
      isExplicitUnreadReset: isExplicitUnreadReset,
      syncState: syncState, pageCount: pageCount,
      updatedAtEpochMillis: updatedAtEpochMillis ?? currentEpochMillis())
  }
  public func updateSession(
    itemId: String, pageCount: Int? = nil, preferences: ModelStringMap<String>? = nil
  ) {
    updateSession(itemId: itemId, pageCount: pageCount, preferences: preferences ?? [:])
  }
  public func updateSession(
    item: ReadableItem, pageCount: Int? = nil, preferences: ModelStringMap<String> = [:]
  ) {
    updateSession(itemId: item.id, pageCount: pageCount, preferences: preferences)
  }
  // These three are intentional Kotlin default bodies, not default-argument forwarding overloads.
  public func flushPendingWrites() async throws {}
  public func requestFlushPendingWrites() {}
  public func replaceSession(itemId: String, replacement: ReaderSessionSnapshot?) {}
}

// Data-class equality uses literal UTF-16 strings and Java's boxed floating-point identity.
extension ReaderProgressSnapshot {
  private struct Identity: Hashable {
    var itemId: [UInt16]
    var locatorType: LocatorType
    var page: Int?
    var cfi: [UInt16]?
    var percent: UInt64?
    var isFinished: Bool
    var isExplicitUnreadReset: Bool
    var syncState: SyncState
    var updated: Int64
  }
  private var identity: Identity {
    .init(
      itemId: textKey(itemId), locatorType: locatorType, page: page, cfi: cfi.map(textKey),
      percent: percent.map { $0.isNaN ? Double.nan.bitPattern : $0.bitPattern },
      isFinished: isFinished,
      isExplicitUnreadReset: isExplicitUnreadReset, syncState: syncState,
      updated: updatedAtEpochMillis)
  }
  public static func == (a: Self, b: Self) -> Bool { a.identity == b.identity }
  public func hash(into hasher: inout Hasher) { hasher.combine(identity) }
}
extension ReaderSessionSnapshot {
  private var literalPreferences: ModelStringMap<[UInt16]> {
    ModelStringMap(preferences.map { ($0.key, textKey($0.value)) })
  }
  public static func == (a: Self, b: Self) -> Bool {
    textEquals(a.itemId, b.itemId) && a.pageCount == b.pageCount
      && a.literalPreferences == b.literalPreferences
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(itemId))
    hasher.combine(pageCount)
    hasher.combine(literalPreferences)
  }
}
extension ReaderChapterPosition {
  private var startBits: [UInt32] { starts.map { $0.isNaN ? Float.nan.bitPattern : $0.bitPattern } }
  public static func == (a: Self, b: Self) -> Bool {
    a.index == b.index && a.count == b.count && a.title.map(textKey) == b.title.map(textKey)
      && a.startBits == b.startBits
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(index)
    hasher.combine(count)
    hasher.combine(title.map(textKey))
    hasher.combine(startBits)
  }
}
extension ReaderLocator {
  public static func == (a: Self, b: Self) -> Bool {
    a.locatorType == b.locatorType && a.page == b.page && a.cfi.map(textKey) == b.cfi.map(textKey)
      && a.percent.map { $0.isNaN ? Double.nan.bitPattern : $0.bitPattern }
        == b.percent.map { $0.isNaN ? Double.nan.bitPattern : $0.bitPattern }
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(locatorType)
    hasher.combine(page)
    hasher.combine(cfi.map(textKey))
    hasher.combine(percent.map { $0.isNaN ? Double.nan.bitPattern : $0.bitPattern })
  }
}
