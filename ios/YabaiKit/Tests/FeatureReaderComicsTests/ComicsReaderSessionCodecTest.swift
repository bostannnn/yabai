import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicsReaderSessionCodecTest {
  @Test("restore comic reader preferences defaults missing values") func test0() throws {

    let optionalRestored = restoreComicReaderPreferences(
      session: ReaderSessionSnapshot(
        itemId: "comic-1",
        preferences: [ComicsReadingDirectionKey: ComicReadingDirection.rtl.rawValue]))

    let restored = try #require(optionalRestored)
    assertEquals(ComicReaderMode.paged, restored.readerMode)
    assertEquals(ComicReadingDirection.rtl, restored.readingDirection)
    assertEquals(ComicPageFitMode.FitPage, restored.pageFitMode)
    assertEquals(ComicSpreadMode.Auto, restored.spreadMode)
    assertEquals(PageTurnStyle.Slide, restored.pageTurnStyle)
    assertEquals(false, restored.splitWidePages)
    assertNull(restored.resumeAnchorPage)
    assertNull(restored.resumeSegment)

  }
  @Test("restore comic reader preferences returns null when no known keys exist") func test1()
    throws
  {

    let optionalRestored = restoreComicReaderPreferences(
      session: ReaderSessionSnapshot(itemId: "comic-1", preferences: ["epub.theme": "Dark"]))

    assertNull(optionalRestored)

  }
  @Test("restore comic reader preferences includes resume anchor page") func test2() throws {

    let optionalRestored = restoreComicReaderPreferences(
      session: ReaderSessionSnapshot(
        itemId: "comic-1",
        preferences: [
          ComicsResumeAnchorPageKey: "12",
          ComicsResumeSegmentKey: ComicPageSegment.RightHalf.rawValue,
        ]))

    let restored = try #require(optionalRestored)
    assertEquals(12, restored.resumeAnchorPage)
    assertEquals(ComicPageSegment.RightHalf, restored.resumeSegment)

  }
  @Test("restore comic reader preferences includes page turn style") func test3() throws {

    let optionalRestored = restoreComicReaderPreferences(
      session: ReaderSessionSnapshot(
        itemId: "comic-1", preferences: [ComicsPageTurnStyleKey: PageTurnStyle.Curl.rawValue]))

    let restored = try #require(optionalRestored)
    assertEquals(PageTurnStyle.Curl, restored.pageTurnStyle)

  }
  @Test("build comic reader preferences patch includes page turn style") func test4() throws {

    let patch = buildComicReaderPreferencesPatch(pageTurnStyle: PageTurnStyle.Curl)

    assertEquals(PageTurnStyle.Curl.rawValue, patch[ComicsPageTurnStyleKey])

  }
}
