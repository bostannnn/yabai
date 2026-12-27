import Testing

@testable import FeatureLibrary

struct LibraryGridConfigurationTest {
  @Test("cover sizes through Large fit at least twice on a 375 pt phone")
  func narrowPhone() throws {
    for size in LibraryCoverSize.allCases where size != .Huge {
      let presentation = libraryGridPresentation(
        maxWidth: 375, startPadding: 16, endPadding: 16, requestedGridCellSizeDp: size.cellSizeDp)
      for scale: Float in [2, 3] {
        let grid = try libraryGridColumns(
          availableWidth: 343, metrics: .init(cellSizeDp: size.cellSizeDp), pixelsPerPoint: scale)
        #expect(grid.count >= 2, "\(size)")
        #expect(grid.count == presentation.selectedGridSize.columnCount)
        #expect(grid.cellWidth * Float(grid.count) + 16 * Float(grid.count - 1) <= 343)
      }
    }
  }
  @Test("grid cell size snaps to supported values") func snapping() {
    for (input, expected) in [
      (10, minLibraryGridCellSizeDp), (83, 70), (90, 96), (118, 96), (119, 140), (130, 140),
      (149, 140), (999, maxLibraryGridCellSizeDp),
    ] {
      #expect(sanitizeLibraryGridCellSizeDp(value: input) == expected)
    }
  }
  @Test("the old 160 and 200 sizes read as Large") func oldSizes() {
    #expect(LibraryCoverSize.of(gridCellSizeDp: 160) == .Large)
    #expect(LibraryCoverSize.of(gridCellSizeDp: 200) == .Large)
    #expect(LibraryCoverSize.of(gridCellSizeDp: 140) == .Medium)
    #expect(LibraryCoverSize.of(gridCellSizeDp: 240) == .Huge)
    #expect(supportedLibraryGridCellSizesDp == [70, 96, 140, 176, 240])
  }
  @Test("every size reads back as itself") func roundTrip() {
    for size in LibraryCoverSize.allCases {
      #expect(LibraryCoverSize.of(gridCellSizeDp: size.cellSizeDp) == size)
    }
  }
  @Test("on a phone Tiny gives four columns and Small three") func phone() {
    func columns(_ size: LibraryCoverSize, _ width: Float) -> Int {
      libraryGridPresentation(
        maxWidth: width, startPadding: 16, endPadding: 16, requestedGridCellSizeDp: size.cellSizeDp
      ).selectedGridSize.columnCount
    }
    for width: Float in [360, 411] {
      #expect(columns(.Tiny, width) == 4)
      #expect(columns(.Small, width) == 3)
      #expect(columns(.Medium, width) == 2)
      #expect(columns(.Huge, width) == 1)
    }
    #expect(columns(.Large, 360) == 1)
    #expect(columns(.Large, 393) == 2)
    #expect(columns(.Huge, 393) == 1)
    #expect(columns(.Large, 411) == 2)
  }
  @Test("only Tiny tiles leave the title out") func titles() {
    #expect(LibraryCoverSize.allCases.filter { !$0.showsTitle } == [.Tiny])
  }
  @Test("docked filters keep the covers near their undocked width instead of stretching")
  func docked() {
    let undockedWidth: Float = 1280 - 88
    let dockedWidth = undockedWidth - 424
    func presentation(_ size: LibraryCoverSize, _ docked: Bool) -> LibraryGridPresentation {
      libraryGridPresentation(
        maxWidth: docked ? dockedWidth : undockedWidth, startPadding: 24, endPadding: 24,
        requestedGridCellSizeDp: size.cellSizeDp, undockedMaxWidth: undockedWidth)
    }
    let undocked = presentation(.Large, false)
    #expect(!undocked.fixedColumns)
    #expect(undocked.selectedGridSize.columnCount == 6)
    let large = presentation(.Large, true)
    #expect(large.fixedColumns)
    #expect(large.selectedGridSize.cellSizeDp == 176)
    #expect(large.selectedGridSize.columnCount == 4)
    #expect(presentation(.Huge, true).selectedGridSize.columnCount == 3)
    #expect(presentation(.Medium, true).selectedGridSize.columnCount == 4)
    #expect(presentation(.Small, true).selectedGridSize.columnCount == 6)
    #expect(presentation(.Tiny, true).selectedGridSize.columnCount == 8)
  }
  @Test("grid size options keep only values that change the layout") func options() {
    let options = availableLibraryGridSizeOptions(maxWidth: 900, startPadding: 16, endPadding: 16)
    #expect(options.map(\.cellSizeDp) == [70, 96, 140, 176, 240])
    #expect(options.map(\.columnCount) == [10, 7, 5, 4, 3])
  }
  @Test("large covers, the default, keep their column counts with the tablet gutter") func gutter()
  {
    for (width, gutter, count): (Float, Float, Int) in [
      (411, 16, 2), (800, 24, 4), (914, 24, 4), (1280 - 88, 24, 6), (1292 - 88, 24, 6),
    ] {
      #expect(
        libraryGridPresentation(
          maxWidth: width, startPadding: gutter, endPadding: gutter,
          requestedGridCellSizeDp: largeLibraryGridCellSizeDp
        ).selectedGridSize.columnCount == count)
    }
  }
  @Test("compact layouts reduce scrolling prefetch") func compactPrefetch() {
    let value = libraryGridPresentation(
      maxWidth: 660, startPadding: 16, endPadding: 16, requestedGridCellSizeDp: 140)
    #expect(value.selectedGridSize.cellSizeDp == 140)
    #expect(value.scrollingPrefetchItemLimit == 2)
  }
  @Test func defaultLargeUsesLargeThumbnail() {
    #expect(LibraryGridMetrics().cellSizeDp == 176)
    #expect(libraryGridCoverImageVariant(gridCellSizeDp: 96) == .Grid)
    #expect(libraryGridCoverImageVariant(gridCellSizeDp: 175) == .Grid)
    #expect(libraryGridCoverImageVariant(gridCellSizeDp: 176) == .GridLarge)
  }
  @Test("large grid cells use larger cover thumbnails") func thumbnails() {
    #expect(libraryGridCoverImageVariant(gridCellSizeDp: 160) == .Grid)
    #expect(libraryGridCoverImageVariant(gridCellSizeDp: 180) == .GridLarge)
    #expect(libraryGridCoverImageVariant(gridCellSizeDp: 200) == .GridExtraLarge)
    #expect(libraryGridCoverImageVariant(gridCellSizeDp: 240) == .GridExtraLarge)
  }
  @Test("wider layouts keep overflow button visible") func widePrefetch() {
    let value = libraryGridPresentation(
      maxWidth: 900, startPadding: 16, endPadding: 16, requestedGridCellSizeDp: 200)
    #expect(value.selectedGridSize.cellSizeDp == 176)
    #expect(value.scrollingPrefetchItemLimit == 4)
  }
  @Test("grid columns match the adaptive grid cells for the same width") func adaptive() throws {
    let columns = try libraryGridColumns(
      availableWidth: 1264, metrics: LibraryGridMetrics(cellSizeDp: 140), pixelsPerPoint: 2)
    // Compose Adaptive: 2528 px, 32 px spacing, 280 px minimum -> 8 cells;
    // 2304 remaining pixels distribute as 288 each (the minimum is 288).
    #expect(columns.count == 8)
    #expect(columns.cellWidth * 2 == 288)
  }
  @Test("grid columns never drop below one column") func minimum() throws {
    let columns = try libraryGridColumns(
      availableWidth: 100, metrics: LibraryGridMetrics(cellSizeDp: 240), pixelsPerPoint: 2)
    #expect(columns.count == 1)
    #expect(columns.cellWidth == 100)
  }
  @Test("grid metrics pick the grid cover variant for their cell size") func metricVariant() {
    #expect(LibraryGridMetrics(cellSizeDp: 140).coverImageVariant == .Grid)
    #expect(LibraryGridMetrics(cellSizeDp: 240).coverImageVariant == .GridExtraLarge)
  }
}
