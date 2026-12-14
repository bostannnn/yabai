import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicReaderLaunchPolicyTest {
  @Test("start from beginning ignores saved progress and resume position") func test0() throws {

    let position = try resolveComicReaderInitialPosition(
      openMode: ReaderOpenMode.StartFromBeginning, savedPage: 24, savedResumeAnchorPage: 23,
      savedResumeSegment: ComicPageSegment.Full, savedResumeScrollOffsetRatio: 0.75,
      lastPageIndex: 29)

    assertEquals(0, position.page)
    assertEquals(0, position.resumeAnchorPage)
    assertEquals(nil, position.resumeSegment)
    assertEquals(nil, position.resumeScrollOffsetRatio)

  }
  @Test("default open restores saved progress") func test1() throws {

    let position = try resolveComicReaderInitialPosition(
      openMode: ReaderOpenMode.Default, savedPage: 24, savedResumeAnchorPage: 23,
      savedResumeSegment: ComicPageSegment.Full, savedResumeScrollOffsetRatio: 0.75,
      lastPageIndex: 29)

    assertEquals(24, position.page)
    assertEquals(23, position.resumeAnchorPage)
    assertEquals(ComicPageSegment.Full, position.resumeSegment)
    assertEquals(0.75, position.resumeScrollOffsetRatio)

  }
  @Test("continuous end navigation only triggers on user overscroll at list end") func test2()
    throws
  {

    assertTrue(
      shouldNavigatePastContinuousEnd(
        canScrollForward: false, availableY: -48, source: ComicNestedScrollSource.UserInput,
        alreadyTriggered: false))
    assertFalse(
      shouldNavigatePastContinuousEnd(
        canScrollForward: true, availableY: -48, source: ComicNestedScrollSource.UserInput,
        alreadyTriggered: false))
    assertFalse(
      shouldNavigatePastContinuousEnd(
        canScrollForward: false, availableY: -12, source: ComicNestedScrollSource.UserInput,
        alreadyTriggered: false))
    assertFalse(
      shouldNavigatePastContinuousEnd(
        canScrollForward: false, availableY: -48, source: ComicNestedScrollSource.SideEffect,
        alreadyTriggered: false))

  }
  @Test("reader display title prefers comic metadata over raw item title") func test3() throws {

    let item = ReadableItem(
      id: "kavita:item:volume-2", sourceType: SourceType.KAVITA, libraryId: "kavita:library:1",
      title: "Chapter -100000", format: FormatType.CBZ,
      comicMetadata: ComicMetadata(series: "One Piece", volume: "2"))

    assertEquals(
      ComicReaderTitles(title: "One Piece", subtitle: "Volume 2"), comicReaderTitles(item: item))

  }
  @Test("reader display title does not synthesize chapter labels from issue number") func test4()
    throws
  {

    let item = ReadableItem(
      id: "kavita:item:volume-2", sourceType: SourceType.KAVITA, libraryId: "kavita:library:1",
      title: "Volume 2.cbz", format: FormatType.CBZ,
      comicMetadata: ComicMetadata(series: "One Piece", issueNumber: "-10000"))

    assertEquals(
      ComicReaderTitles(title: "One Piece", subtitle: "Volume 2.cbz"), comicReaderTitles(item: item)
    )

  }
}
