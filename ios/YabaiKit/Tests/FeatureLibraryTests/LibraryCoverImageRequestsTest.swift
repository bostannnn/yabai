import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryCoverImageRequestsTest {
  @Test("libraryCoverImageRequestSize uses high quality minimum dimensions") func test0() throws {
    libraryAssertEqual(
      IntSize(width: 480, height: 720),
      libraryCoverImageRequestSize(LibraryCoverImageVariant.Grid))
    libraryAssertEqual(
      IntSize(width: 720, height: 1080),
      libraryCoverImageRequestSize(LibraryCoverImageVariant.GridLarge))
    libraryAssertEqual(
      IntSize(width: 960, height: 1440),
      libraryCoverImageRequestSize(LibraryCoverImageVariant.GridExtraLarge))
    libraryAssertEqual(
      IntSize(width: 320, height: 480),
      libraryCoverImageRequestSize(LibraryCoverImageVariant.ShelfPreview))
    libraryAssertEqual(
      IntSize(width: 960, height: 1440),
      libraryCoverImageRequestSize(LibraryCoverImageVariant.Detailed))
  }

  @Test("libraryCoverImageRequestSize grows for very dense displays") func test1() throws {
    libraryAssertEqual(
      IntSize(width: 960, height: 1440),
      libraryCoverImageRequestSize(LibraryCoverImageVariant.GridExtraLarge, density: 4))
    libraryAssertEqual(
      IntSize(width: 1280, height: 1920),
      libraryCoverImageRequestSize(LibraryCoverImageVariant.Detailed, density: 4))
  }

  @Test("grid covers keep full quality decode policy") func test2() throws {
    libraryAssertEqual(
      LibraryCoverImageDecodePolicy(allowHardware: true, bitmapConfig: nil),
      libraryCoverImageDecodePolicy(LibraryCoverImageVariant.Grid))
    libraryAssertEqual(
      LibraryCoverImageDecodePolicy(allowHardware: true, bitmapConfig: nil),
      libraryCoverImageDecodePolicy(LibraryCoverImageVariant.GridLarge))
    libraryAssertEqual(
      LibraryCoverImageDecodePolicy(allowHardware: true, bitmapConfig: nil),
      libraryCoverImageDecodePolicy(LibraryCoverImageVariant.GridExtraLarge))
  }

  @Test("shelf covers keep full quality decode policy") func test3() throws {
    libraryAssertEqual(
      LibraryCoverImageDecodePolicy(allowHardware: true, bitmapConfig: nil),
      libraryCoverImageDecodePolicy(LibraryCoverImageVariant.ShelfPreview))
    libraryAssertEqual(
      LibraryCoverImageDecodePolicy(allowHardware: true, bitmapConfig: nil),
      libraryCoverImageDecodePolicy(LibraryCoverImageVariant.ShelfRow))
  }

  @Test("detailed cover keeps hardware quality policy") func test4() throws {
    libraryAssertEqual(
      LibraryCoverImageDecodePolicy(allowHardware: true, bitmapConfig: nil),
      libraryCoverImageDecodePolicy(LibraryCoverImageVariant.Detailed))
  }
}
