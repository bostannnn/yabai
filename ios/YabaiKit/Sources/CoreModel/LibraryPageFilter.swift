// Port of LibraryPageFilter.kt. Keep behavior aligned with Android.
import Foundation

public struct LibraryPageRange: Hashable, Sendable, ModelCopying {
  public var min: Int?
  public var max: Int?
  public var includeUnknown: Bool
  public var keepsEverything: Bool { min == nil && max == nil && includeUnknown }

  public init(
    min: Int? = nil,
    max: Int? = nil,
    includeUnknown: Bool = false
  ) {
    self.min = min
    self.max = max
    self.includeUnknown = includeUnknown
  }
}

public struct LibraryPageHistogram: Hashable, Sendable, ModelCopying {
  public var bars: [Int]
  public var unknown: Int

  public init(
    bars: [Int] = [],
    unknown: Int = 0
  ) {
    self.bars = bars
    self.unknown = unknown
  }
}
extension LibraryPageRange {
  public func contains(_ pageCount: Int) -> Bool {
    (min.map { pageCount >= $0 } ?? true) && (max.map { pageCount <= $0 } ?? true)
  }
  public func matches(_ pageCount: Int?) -> Bool { pageCount.map(contains) ?? includeUnknown }
}
extension ReadableItem {
  public func libraryPageCount() -> Int? {
    format == .EPUB ? printedPageCount() : pageCount.flatMap { $0 > 0 ? $0 : nil }
  }
}
public let LibraryPageStops = [
  0, 10, 20, 30, 40, 50, 75, 100, 150, 200, 250, 300, 400, 500, 750, 1000,
]
extension LibraryPageHistogram { public var hasKnownLengths: Bool { bars.contains { $0 > 0 } } }
public func libraryPageBarIndex(_ pageCount: Int) -> Int {
  clamped(LibraryPageStops.lastIndex { pageCount >= $0 } ?? -1, 0, LibraryPageStops.count - 2)
}
public func buildLibraryPageHistogram(_ items: [ReadableItem], pageCountOf: (ReadableItem) -> Int?)
  -> LibraryPageHistogram
{
  var bars = Array(repeating: 0, count: LibraryPageStops.count - 1)
  var unknown = 0
  for item in items {
    if let pages = pageCountOf(item) { bars[libraryPageBarIndex(pages)] += 1 } else { unknown += 1 }
  }
  return LibraryPageHistogram(bars: bars, unknown: unknown)
}
