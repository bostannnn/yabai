import CoreModel
import Foundation
import YabaiUI

public struct LibraryGridSizeOption: Hashable, Sendable, ModelCopying {
  public var cellSizeDp: Int
  public var columnCount: Int
  public init(cellSizeDp: Int, columnCount: Int) {
    self.cellSizeDp = cellSizeDp
    self.columnCount = columnCount
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.cellSizeDp == rhs.cellSizeDp && lhs.columnCount == rhs.columnCount
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(cellSizeDp)
    hasher.combine(columnCount)
  }
}
public struct LibraryGridMetrics: Hashable, Sendable, ModelCopying {
  public var cellSizeDp: Int
  public init(cellSizeDp: Int = defaultLibraryGridCellSizeDp) {
    self.cellSizeDp = cellSizeDp
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.cellSizeDp == rhs.cellSizeDp
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(cellSizeDp)
  }
}
public struct LibraryGridColumns: Hashable, Sendable, ModelCopying {
  public var count: Int
  public var cellWidth: Float
  public init(count: Int, cellWidth: Float) {
    self.count = count
    self.cellWidth = cellWidth
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.count == rhs.count
      && (lhs.cellWidth.isNaN ? Float.nan.bitPattern : lhs.cellWidth.bitPattern)
        == (rhs.cellWidth.isNaN ? Float.nan.bitPattern : rhs.cellWidth.bitPattern)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(count)
    hasher.combine((cellWidth.isNaN ? Float.nan.bitPattern : cellWidth.bitPattern))
  }
}
struct LibraryGridPresentation: Hashable, Sendable, ModelCopying {
  var selectedGridSize: LibraryGridSizeOption
  var availableGridSizes: [LibraryGridSizeOption]
  var scrollingPrefetchItemLimit: Int
  var fixedColumns: Bool
  init(
    selectedGridSize: LibraryGridSizeOption, availableGridSizes: [LibraryGridSizeOption],
    scrollingPrefetchItemLimit: Int, fixedColumns: Bool = false
  ) {
    self.selectedGridSize = selectedGridSize
    self.availableGridSizes = availableGridSizes
    self.scrollingPrefetchItemLimit = scrollingPrefetchItemLimit
    self.fixedColumns = fixedColumns
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.selectedGridSize == rhs.selectedGridSize && lhs.availableGridSizes == rhs.availableGridSizes
      && lhs.scrollingPrefetchItemLimit == rhs.scrollingPrefetchItemLimit
      && lhs.fixedColumns == rhs.fixedColumns
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(selectedGridSize)
    hasher.combine(availableGridSizes)
    hasher.combine(scrollingPrefetchItemLimit)
    hasher.combine(fixedColumns)
  }
}

// Use Loop’s starting density only when the preference is absent.
public let defaultLibraryGridCellSizeDp = LibraryCoverSize.Large.cellSizeDp
internal let largeLibraryGridCellSizeDp = 176
public let minLibraryGridCellSizeDp = 70
public let maxLibraryGridCellSizeDp = 240
internal let supportedLibraryGridCellSizesDp = LibraryCoverSize.allCases.map(\.cellSizeDp)
public enum LibraryCoverSize: String, CaseIterable, Hashable, Sendable {
  case Tiny, Small, Medium, Large, Huge
  public var label: String { rawValue }
  public var cellSizeDp: Int {
    switch self {
    case .Tiny: 70
    case .Small: 96
    case .Medium: 140
    case .Large: largeLibraryGridCellSizeDp
    case .Huge: 240
    }
  }
  public var showsTitle: Bool { self != .Tiny }

  // Reflow titled covers at accessibility sizes without changing the saved
  // density or its metadata rules. Tiny has no text to accommodate.
  package func layoutCellSize(largeText: Bool) -> Int {
    largeText && showsTitle ? max(cellSizeDp, Self.Medium.cellSizeDp) : cellSizeDp
  }
  public static func of(gridCellSizeDp: Int) -> Self {
    allCases.first { $0.cellSizeDp == sanitizeLibraryGridCellSizeDp(value: gridCellSizeDp) }
      ?? .Large
  }
}
internal let libraryGridHorizontalSpacingDp = Float(AppLayout.gridGap)
internal let libraryGridNavigationEndPaddingDp: Float = 44
public let LibraryCoverAspectRatio: Float = 2 / 3
extension LibraryGridMetrics {
  public var spacing: Float { libraryGridHorizontalSpacingDp }
  public var coverImageVariant: LibraryCoverImageVariant {
    libraryGridCoverImageVariant(gridCellSizeDp: cellSizeDp)
  }
}
// From the 375 pt phone up, keep room for two Large jackets.
private func gridMinimum(_ size: Int, available: Float) -> Int {
  let phoneWidth = 375 - 2 * Float(AppLayout.gutter)
  guard size == largeLibraryGridCellSizeDp, available >= phoneWidth,
    available < 2 * Float(size) + libraryGridHorizontalSpacingDp else {
    return size
  }
  return Int((available - libraryGridHorizontalSpacingDp) / 2)
}
public func libraryGridColumns(
  availableWidth: Float, metrics: LibraryGridMetrics, pixelsPerPoint: Float
) throws -> LibraryGridColumns {
  let width = try roundedProgress(availableWidth * pixelsPerPoint)
  let spacing = try roundedProgress(metrics.spacing * pixelsPerPoint)
  let minimum = try roundedProgress(
    Float(gridMinimum(sanitizeLibraryGridCellSizeDp(value: metrics.cellSizeDp), available: availableWidth)) * pixelsPerPoint)
  guard minimum + spacing != 0 else { throw LibraryNumberError.invalidRange }
  let count = max((width + spacing) / (minimum + spacing), 1)
  let cell = max((width - spacing * (count - 1)) / count, 0)
  return LibraryGridColumns(count: count, cellWidth: Float(cell) / pixelsPerPoint)
}
public func sanitizeLibraryGridCellSizeDp(value: Int) -> Int {
  switch value {
  case ...83: 70
  case ...118: 96
  case ...150: 140
  case 220...: 240
  default: largeLibraryGridCellSizeDp
  }
}
internal func libraryGridPresentation(
  maxWidth: Float, startPadding: Float, endPadding: Float, requestedGridCellSizeDp: Int,
  undockedMaxWidth: Float? = nil
) -> LibraryGridPresentation {
  let undocked = undockedMaxWidth ?? maxWidth
  let docked = undocked > maxWidth
  let width = docked ? undocked : maxWidth
  let options = availableLibraryGridSizeOptions(
    maxWidth: width, startPadding: startPadding, endPadding: endPadding)
  let sanitized = sanitizeLibraryGridCellSizeDp(value: requestedGridCellSizeDp)
  let requested = libraryGridColumnCount(width, startPadding, endPadding, sanitized)
  var selected =
    options.first { $0.columnCount == requested } ?? options.min {
      abs($0.cellSizeDp - sanitized) < abs($1.cellSizeDp - sanitized)
    } ?? LibraryGridSizeOption(cellSizeDp: sanitized, columnCount: requested)
  if docked {
    let cell = libraryGridCellWidthDp(undocked, startPadding, endPadding, selected.columnCount)
    let wide = libraryGridColumnCount(
      maxWidth, startPadding, endPadding, kotlinInt(Double(floor(cell))))
    selected.columnCount =
      [wide, wide + 1].min {
        abs(log(libraryGridCellWidthDp(maxWidth, startPadding, endPadding, $0) / cell))
          < abs(log(libraryGridCellWidthDp(maxWidth, startPadding, endPadding, $1) / cell))
      } ?? wide
  }
  return LibraryGridPresentation(
    selectedGridSize: selected, availableGridSizes: options,
    scrollingPrefetchItemLimit: selected.cellSizeDp <= 140 ? 2 : 4, fixedColumns: docked)
}
public func libraryGridCoverImageVariant(gridCellSizeDp: Int) -> LibraryCoverImageVariant {
  if gridCellSizeDp >= 200 { return .GridExtraLarge }
  if gridCellSizeDp >= largeLibraryGridCellSizeDp { return .GridLarge }
  return .Grid
}
public func availableLibraryGridSizeOptions(maxWidth: Float, startPadding: Float, endPadding: Float)
  -> [LibraryGridSizeOption]
{
  var byCount = ModelOrderedMap<Int, LibraryGridSizeOption>()
  for cell in supportedLibraryGridCellSizesDp {
    let count = libraryGridColumnCount(maxWidth, startPadding, endPadding, cell)
    byCount[count] = LibraryGridSizeOption(cellSizeDp: cell, columnCount: count)
  }
  return byCount.values.sorted { $0.cellSizeDp < $1.cellSizeDp }
}
private func libraryGridColumnCount(_ width: Float, _ start: Float, _ end: Float, _ minimum: Int)
  -> Int
{
  let available = libraryGridAvailableWidthDp(width, start, end)
  return max(
    kotlinInt(
      Double(
        floor(
          (available + libraryGridHorizontalSpacingDp)
            / (Float(gridMinimum(minimum, available: available)) + libraryGridHorizontalSpacingDp)))), 1)
}
private func libraryGridCellWidthDp(_ width: Float, _ start: Float, _ end: Float, _ count: Int)
  -> Float
{
  (libraryGridAvailableWidthDp(width, start, end) - libraryGridHorizontalSpacingDp
    * Float(count - 1)) / Float(count)
}
private func libraryGridAvailableWidthDp(_ width: Float, _ start: Float, _ end: Float) -> Float {
  max(width - start - end, Float(minLibraryGridCellSizeDp))
}
