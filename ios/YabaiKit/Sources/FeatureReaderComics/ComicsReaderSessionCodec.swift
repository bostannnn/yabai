import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public let ComicsReaderModeKey = "readerMode"
public let ComicsReadingDirectionKey = "readingDirection"
public let ComicsPageFitModeKey = "pageFitMode"
public let ComicsSpreadModeKey = "spreadMode"
public let ComicsPageTurnStyleKey = "pageTurnStyle"
public let ComicsSplitWidePagesKey = "splitWidePages"
public let ComicsResumeAnchorPageKey = "resumeAnchorPage"
public let ComicsResumeSegmentKey = "resumeSegment"
public let ComicsResumeScrollOffsetRatioKey = "resumeScrollOffsetRatio"
public let ComicsResumeProgressPageKey = "resumeProgressPage"
public func restoreComicReaderPreferences(session: ReaderSessionSnapshot?)
  -> ComicReaderPreferencesSnapshot?
{ restoreComicReaderPreferences(preferences: session?.preferences ?? [:]) }
public func restoreComicReaderPreferences(preferences: ModelStringMap<String>)
  -> ComicReaderPreferencesSnapshot?
{
  let keys = [
    ComicsReaderModeKey, ComicsReadingDirectionKey, ComicsPageFitModeKey, ComicsSpreadModeKey,
    ComicsPageTurnStyleKey, ComicsSplitWidePagesKey, ComicsResumeAnchorPageKey,
    ComicsResumeSegmentKey, ComicsResumeScrollOffsetRatioKey,
  ]
  guard keys.contains(where: { preferences[$0] != nil }) else { return nil }
  let readerMode =
    preferences[ComicsReaderModeKey].flatMap(ComicReaderMode.init(rawValue:)) ?? .paged
  let readingDirection =
    preferences[ComicsReadingDirectionKey].flatMap(ComicReadingDirection.init(rawValue:)) ?? .ltr
  let pageFitMode =
    preferences[ComicsPageFitModeKey].flatMap(ComicPageFitMode.init(rawValue:)) ?? .FitPage
  let spreadMode =
    preferences[ComicsSpreadModeKey].flatMap(ComicSpreadMode.init(rawValue:)) ?? .Auto
  let pageTurnStyle =
    preferences[ComicsPageTurnStyleKey].flatMap(PageTurnStyle.init(rawValue:)) ?? .Slide
  let splitWidePages = preferences[ComicsSplitWidePagesKey].map { textEquals($0, "true") } ?? false
  let resumeAnchorPage = preferences[ComicsResumeAnchorPageKey].flatMap(kotlinIntOrNull)
  let resumeSegment = preferences[ComicsResumeSegmentKey].flatMap(ComicPageSegment.init(rawValue:))
  let resumeScrollOffsetRatio = preferences[ComicsResumeScrollOffsetRatioKey].flatMap(
    readerFloatOrNull
  ).flatMap { sanitizeComicResumeScrollOffsetRatio(ratio: $0) }
  let resumeProgressPage = preferences[ComicsResumeProgressPageKey].flatMap(kotlinIntOrNull)
  return ComicReaderPreferencesSnapshot(
    readerMode: readerMode, readingDirection: readingDirection, pageFitMode: pageFitMode,
    spreadMode: spreadMode, pageTurnStyle: pageTurnStyle, splitWidePages: splitWidePages,
    resumeAnchorPage: resumeAnchorPage, resumeSegment: resumeSegment,
    resumeScrollOffsetRatio: resumeScrollOffsetRatio, resumeProgressPage: resumeProgressPage)
}
public func restoreComicReadingDirectionOverride(session: ReaderSessionSnapshot?)
  -> ComicReadingDirection?
{ restoreComicReadingDirectionOverride(preferences: session?.preferences ?? [:]) }
public func restoreComicReadingDirectionOverride(preferences: ModelStringMap<String>)
  -> ComicReadingDirection?
{
  preferences[ComicsReadingDirectionKey].flatMap(nonblank).flatMap(
    ComicReadingDirection.init(rawValue:))
}
public func restoreComicReaderModeOverride(session: ReaderSessionSnapshot?) -> ComicReaderMode? {
  restoreComicReaderModeOverride(preferences: session?.preferences ?? [:])
}
public func restoreComicReaderModeOverride(preferences: ModelStringMap<String>) -> ComicReaderMode?
{ preferences[ComicsReaderModeKey].flatMap(nonblank).flatMap(ComicReaderMode.init(rawValue:)) }
public func buildComicReaderPreferencesMap(preferences: ComicReaderPreferencesSnapshot)
  -> ModelStringMap<String>
{
  [
    ComicsReaderModeKey: preferences.readerMode.rawValue,
    ComicsReadingDirectionKey: preferences.readingDirection.rawValue,
    ComicsPageFitModeKey: preferences.pageFitMode.rawValue,
    ComicsSpreadModeKey: preferences.spreadMode.rawValue,
    ComicsPageTurnStyleKey: preferences.pageTurnStyle.rawValue,
    ComicsSplitWidePagesKey: preferences.splitWidePages ? "true" : "false",
    ComicsResumeAnchorPageKey: preferences.resumeAnchorPage.map { String($0) } ?? "",
    ComicsResumeSegmentKey: preferences.resumeSegment?.rawValue ?? "",
    ComicsResumeScrollOffsetRatioKey: preferences.resumeScrollOffsetRatio.map(
      comicPreferenceFloatString) ?? "",
    ComicsResumeProgressPageKey: preferences.resumeProgressPage.map { String($0) } ?? "",
  ]
}
public func buildComicReaderPreferencesPatch(
  readerMode: ComicReaderMode? = nil, readingDirection: ComicReadingDirection? = nil,
  pageFitMode: ComicPageFitMode? = nil, spreadMode: ComicSpreadMode? = nil,
  pageTurnStyle: PageTurnStyle? = nil, splitWidePages: Bool? = nil, resumeAnchorPage: Int? = nil,
  resumeSegment: ComicPageSegment? = nil, resumeScrollOffsetRatio: Float? = nil
) -> ModelStringMap<String> {
  var result: ModelStringMap<String> = [:]
  if let value = readerMode { result[ComicsReaderModeKey] = value.rawValue }
  if let value = readingDirection { result[ComicsReadingDirectionKey] = value.rawValue }
  if let value = pageFitMode { result[ComicsPageFitModeKey] = value.rawValue }
  if let value = spreadMode { result[ComicsSpreadModeKey] = value.rawValue }
  if let value = pageTurnStyle { result[ComicsPageTurnStyleKey] = value.rawValue }
  if let value = splitWidePages { result[ComicsSplitWidePagesKey] = value ? "true" : "false" }
  if let value = resumeAnchorPage { result[ComicsResumeAnchorPageKey] = String(value) }
  if let value = resumeSegment { result[ComicsResumeSegmentKey] = value.rawValue }
  if let value = resumeScrollOffsetRatio {
    result[ComicsResumeScrollOffsetRatioKey] = comicPreferenceFloatString(value)
  }
  return result
}
public func clearComicReaderPosition(session: ReaderSessionSnapshot?) -> ReaderSessionSnapshot? {
  guard var existing = session else { return nil }
  for key in [
    ComicsResumeAnchorPageKey, ComicsResumeSegmentKey, ComicsResumeScrollOffsetRatioKey,
    ComicsResumeProgressPageKey,
  ] { existing.preferences[key] = nil }
  if existing == session { return existing }
  return existing.pageCount == nil && existing.preferences.isEmpty ? nil : existing
}

// Kotlin Float.toString uses plain notation in [1e-3, 1e7), otherwise an uppercase
// exponent without a plus sign or leading zeros. Preserve Float's shortest round-trip digits.
func comicPreferenceFloatString(_ value: Float) -> String {
  if value.isNaN { return "NaN" }
  if value.isInfinite { return value.sign == .minus ? "-Infinity" : "Infinity" }
  if value == 0 { return value.sign == .minus ? "-0.0" : "0.0" }
  let sign = value.sign == .minus ? "-" : ""
  let parts = String(abs(value)).lowercased().split(separator: "e")
  guard let mantissa = parts.first else { return String(value) }
  let decimal = mantissa.split(separator: ".", omittingEmptySubsequences: false)
  let integer = decimal.first.map(String.init) ?? "0"
  let fraction = decimal.count > 1 ? String(decimal[1]) : ""
  let explicitExponent = parts.count > 1 ? Int(parts[1]) ?? 0 : 0
  let raw = Array((integer + fraction).utf8)
  guard let first = raw.firstIndex(where: { $0 != 48 }),
    let last = raw.lastIndex(where: { $0 != 48 })
  else { return sign + "0.0" }
  let digits = Array(raw[first...last])
  let exponent = integer.utf8.count - first - 1 + explicitExponent
  if exponent < -3 || exponent >= 7 {
    let head = String(decoding: digits.prefix(1), as: UTF8.self)
    let tail = digits.count > 1 ? String(decoding: digits.dropFirst(), as: UTF8.self) : "0"
    return sign + head + "." + tail + "E" + String(exponent)
  }
  let point = exponent + 1
  if point <= 0 {
    return sign + "0." + String(repeating: "0", count: -point)
      + String(decoding: digits, as: UTF8.self)
  }
  if point >= digits.count {
    return sign + String(decoding: digits, as: UTF8.self)
      + String(repeating: "0", count: point - digits.count) + ".0"
  }
  return sign + String(decoding: digits.prefix(point), as: UTF8.self) + "."
    + String(decoding: digits.dropFirst(point), as: UTF8.self)
}
