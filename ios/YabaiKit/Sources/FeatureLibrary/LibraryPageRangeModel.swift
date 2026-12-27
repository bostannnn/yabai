import CoreModel
import Foundation

internal let LibraryPagePositionEnd = LibraryPageStops.count - 1
internal let LibraryPageScaleMarks: [(Float, String)] = {
  [0, 100, 300, LibraryPageStops.last ?? 1000].map { stop in
    (
      libraryPagePosition(pageCount: stop) / Float(LibraryPagePositionEnd),
      libraryIntegerLabel(stop, locale: .current) + (stop == LibraryPageStops.last ? "+" : "")
    )
  }
}()
internal func libraryPageSliderPositions(range: LibraryPageRange?) -> ClosedRange<Float> {
  let start = range?.min.map { libraryPagePosition(pageCount: $0) } ?? 0
  let end = range?.max.map { libraryPagePosition(pageCount: $0) } ?? Float(LibraryPagePositionEnd)
  return start...max(start, end)
}
internal func libraryPagePosition(pageCount: Int) -> Float {
  if pageCount <= 0 { return 0 }
  guard let upper = LibraryPageStops.firstIndex(where: { $0 > pageCount }), upper > 0 else {
    return Float(LibraryPagePositionEnd)
  }
  let lower = upper - 1
  return Float(lower) + Float(pageCount - LibraryPageStops[lower])
    / Float(LibraryPageStops[upper] - LibraryPageStops[lower])
}
internal func snapLibraryPagePositions(current: ClosedRange<Float>, moved: ClosedRange<Float>)
  throws -> ClosedRange<Float>
{
  let start =
    try moved.lowerBound != current.lowerBound
    ? Float(roundedProgress(moved.lowerBound)) : moved.lowerBound
  let end =
    try moved.upperBound != current.upperBound
    ? Float(roundedProgress(moved.upperBound)) : moved.upperBound
  return start...max(start, end)
}
internal func libraryPageRangeAt(positions: ClosedRange<Float>, current: LibraryPageRange?) throws
  -> LibraryPageRange?
{
  func bound(_ position: Float, _ fallback: Int?, _ open: Int) throws -> Int? {
    let index = try roundedProgress(position)
    guard Float(index) == position else { return fallback }
    guard LibraryPageStops.indices.contains(index) else { throw LibraryNumberError.invalidRange }
    return index == open ? nil : LibraryPageStops[index]
  }
  return try libraryPageRange(
    min: bound(positions.lowerBound, current?.min, 0),
    max: bound(positions.upperBound, current?.max, LibraryPagePositionEnd),
    includeUnknown: current?.includeUnknown ?? false)
}
internal func libraryPageRange(min: Int?, max: Int?, includeUnknown: Bool) -> LibraryPageRange? {
  let low = min.flatMap { $0 > 0 ? $0 : nil }
  if low == nil && max == nil { return nil }
  if let low, let max, max < low {
    return LibraryPageRange(min: max > 0 ? max : nil, max: low, includeUnknown: includeUnknown)
  }
  return LibraryPageRange(min: low, max: max, includeUnknown: includeUnknown)
}
internal struct LibraryPageBarRange: Hashable, Sendable {
  let first: Int
  let last: Int
}
internal func libraryPageHighlightedBars(positions: ClosedRange<Float>) -> LibraryPageBarRange {
  LibraryPageBarRange(
    first: kotlinInt(Double(floor(positions.lowerBound))),
    last: kotlinInt(Double(ceil(positions.upperBound))) - 1)
}
internal func libraryPageBoundInput(text: String) -> String {
  String(
    decoding: text.utf16.filter { UnicodeScalar($0)?.properties.numericType == .decimal }.prefix(5),
    as: UTF16.self)
}
internal func parseLibraryPageBound(text: String) -> Int? {
  kotlinIntOrNull(libraryPageBoundInput(text: text))
}
internal func libraryPageRangeText(range: LibraryPageRange?, locale: Locale = .current) -> String {
  let format = { (value: Int) in libraryIntegerLabel(value, locale: locale) }
  if let low = range?.min, let high = range?.max {
    return low == high ? format(low) : "\(format(low))–\(format(high))"
  }
  if let low = range?.min { return "\(format(low))+" }
  if let high = range?.max { return "Up to \(format(high))" }
  return "Any"
}
internal func libraryPageRangeChipLabel(range: LibraryPageRange, locale: Locale = .current)
  -> String
{
  if range.min == nil && range.max == nil { return "Known lengths" }
  return libraryPageRangeText(range: range, locale: locale) + " pages"
    + (range.includeUnknown ? " or unknown" : "")
}
internal func libraryUnknownLengthText(count: Int, locale: Locale = .current) -> String {
  count == 1
    ? "1 book has no page count"
    : "\(libraryIntegerLabel(count, locale: locale)) books have no page count"
}
