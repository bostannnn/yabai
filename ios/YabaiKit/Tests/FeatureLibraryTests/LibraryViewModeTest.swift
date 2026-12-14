import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryViewModeTest {
  @Test("grid cell size defaults to the balanced preset") func test1() throws {
    // Adapted for the iPhone default (layout.md).
    libraryAssertEqual(96, defaultLibraryGridCellSizeDp)
  }

  @Test("grid cell size stays within the supported range") func test2() throws {
    libraryAssertEqual(minLibraryGridCellSizeDp, sanitizeLibraryGridCellSizeDp(value: 10))
    libraryAssertEqual(maxLibraryGridCellSizeDp, sanitizeLibraryGridCellSizeDp(value: 999))
  }
}
