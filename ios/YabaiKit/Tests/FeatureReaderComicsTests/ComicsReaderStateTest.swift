import CoreCommon
import CoreGraphics
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation
import Testing

@testable import FeatureReaderComics

@MainActor struct ComicsReaderStateTest {
  @Test func finishSurvivesSavesAndScrollingOnTheLastPageUntilTheReaderChangesPages() throws {
    let state = comicsReaderState(initialReaderMode: .verticalScroll)
    try state.onContinuousPositionSettled(pageIndex: 5, offsetRatio: 0)
    #expect(!state.isFinished(pageCount: 6))
    try state.finishBook()
    #expect(state.isFinished(pageCount: 6))
    #expect(state.resumeScrollOffsetRatio == ContinuousStripEndOffsetRatio)
    try state.onContinuousPositionSettled(pageIndex: 5, offsetRatio: 0.3)
    let saved = state.save()
    #expect(saved.values.count == 22)
    let old = try ComicsReaderState.restore(.init(values: Array(saved.values.dropLast())), pageCount: 6)
    #expect(!old.explicitlyFinished)
    let restored = try ComicsReaderState.restore(saved, pageCount: 6)
    try restored.onContinuousRestoreLanded(pageIndex: 4, offsetRatio: 0)
    #expect(restored.currentPage == 5 && restored.isFinished(pageCount: 6))
    #expect(restored.savedScrollOffsetRatio == ContinuousStripEndOffsetRatio)
    #expect(try !restored.restorePageIfUnchanged(pageIndex: 2))
    try restored.onContinuousPositionSettled(pageIndex: 4, offsetRatio: 0.9)
    #expect(!restored.isFinished(pageCount: 6))
    try restored.onContinuousPositionSettled(pageIndex: 5, offsetRatio: 0)
    #expect(!restored.isFinished(pageCount: 6))
    #expect(restored.savedScrollOffsetRatio == 0)
  }

  @Test("page turn style defaults to slide") func test0() throws {

    let state = comicsReaderState()

    assertEquals(PageTurnStyle.Slide, state.pageTurnStyle)

  }
  @Test("fit mode labels describe viewport behavior") func test1() throws {

    assertEquals("Fit screen", ComicPageFitMode.FitPage.label)
    assertEquals("Fit width", ComicPageFitMode.FitWidth.label)
    assertEquals("Fit height", ComicPageFitMode.FitHeight.label)

  }
  @Test("pages still coming keep the opening, a missing file is a failure") func test2() throws {

    let downloaded = ReadableItem(
      id: "item-42", sourceType: SourceType.KAVITA, libraryId: "library-1", title: "Private Comic",
      format: FormatType.CBZ)
    let local = downloaded.copy {
      $0.id = "local-1"
      $0.sourceType = .LOCAL
    }
    func diagnostic(kind: ComicPagesUnavailableKind) -> ComicPagesUnavailableDiagnostic {
      return ComicPagesUnavailableDiagnostic(title: "t", detail: "d", kind: kind)
    }

    assertEquals(
      ReaderOpenStatus.Opening(ReaderOpeningStep.Opening),
      diagnostic(kind: ComicPagesUnavailableKind.Loading).openStatus(item: downloaded))
    assertEquals(
      ReaderOpenStatus.Failed(ReaderOpenFailure.DownloadGone),
      diagnostic(kind: ComicPagesUnavailableKind.FileGone).openStatus(item: downloaded))
    assertEquals(
      ReaderOpenStatus.Failed(ReaderOpenFailure.LocalFileGone),
      diagnostic(kind: ComicPagesUnavailableKind.FileGone).openStatus(item: local))
    assertEquals(
      ReaderOpenStatus.Failed(ReaderOpenFailure.NoComicPages),
      diagnostic(kind: ComicPagesUnavailableKind.NoPages).openStatus(item: downloaded))
    assertEquals(
      ReaderOpenStatus.Failed(ReaderOpenFailure.ServerNotConnected(SourceType.KAVITA)),
      diagnostic(kind: ComicPagesUnavailableKind.NotConnected).openStatus(item: downloaded))
    assertEquals(
      ReaderOpenStatus.Failed(ReaderOpenFailure.Unknown),
      ComicPagesUnavailableDiagnostic(title: "t", detail: "d").openStatus(item: local))

  }
  @Test("page settle keeps visible page and normalizes resume anchor") func test3() throws {

    let state = comicsReaderState(initialSpreadMode: ComicSpreadMode.Double)

    try state.onPageSettled(pageIndex: 2, resumeAnchorPage: 1, segment: nil)

    assertEquals(2, state.currentPage)
    assertEquals(1, state.resumeAnchorPage)

  }
  @Test("restoring page also restores resume anchor when no explicit anchor exists") func test4()
    throws
  {

    let state = comicsReaderState(initialSpreadMode: ComicSpreadMode.Double)

    assertTrue(try state.restorePageIfUnchanged(pageIndex: 4))
    assertEquals(4, state.currentPage)
    assertEquals(4, state.resumeAnchorPage)

  }
  @Test("restoring a newer page after the first settle moves the anchor the pager follows")
  func test5() throws {

    let state = comicsReaderState(initialPage: 10, pageCount: 40, initialResumeAnchorPage: 10)

    try state.onPageSettled(pageIndex: 10, resumeAnchorPage: 10)

    assertTrue(try state.restorePageIfUnchanged(pageIndex: 30))
    assertEquals(30, state.currentPage)
    assertEquals(30, state.resumeAnchorPage)

  }
  @Test("restoring the page a webtoon anchor already points at keeps its scroll offset")
  func test6() throws {

    let state = comicsReaderState(
      pageCount: 40, initialReaderMode: ComicReaderMode.verticalScroll, initialResumeAnchorPage: 5,
      initialResumeScrollOffsetRatio: 0.4)

    assertTrue(try state.restorePageIfUnchanged(pageIndex: 5))
    assertEquals(5, state.resumeAnchorPage)
    assertEquals(0.4, (try #require(state.resumeScrollOffsetRatio)), 0.0001)

  }
  @Test("explicit resume anchor restore happens only once") func test7() throws {

    let state = comicsReaderState(initialPage: 3, initialSpreadMode: ComicSpreadMode.Double)

    assertTrue(try state.restoreResumeAnchorIfUnchanged(pageIndex: 2))
    assertEquals(2, state.resumeAnchorPage)
    assertFalse(try state.restoreResumeAnchorIfUnchanged(pageIndex: 1))
    assertEquals(2, state.resumeAnchorPage)

  }
  @Test("switching to vertical scroll reanchors on current page and clears paged resume state")
  func test8() throws {

    let state = comicsReaderState(
      initialPage: 2, initialSpreadMode: ComicSpreadMode.Double, initialResumeAnchorPage: 1,
      initialResumeSegment: ComicPageSegment.Full)

    try state.onReaderModeChanged(mode: ComicReaderMode.verticalScroll)

    assertEquals(ComicReaderMode.verticalScroll, state.readerMode)
    assertEquals(2, state.resumeAnchorPage)
    assertEquals(nil, state.resumeSegment)
    assertEquals(nil, state.resumeScrollOffsetRatio)

  }
  @Test("sync page count preserves current page and anchor when still in range") func test9() throws
  {

    let state = comicsReaderState(
      initialPage: 1, initialSpreadMode: ComicSpreadMode.Double, initialResumeAnchorPage: 1)

    try state.onPageSettled(pageIndex: 2, resumeAnchorPage: 2)
    state.syncPageCount(pageCount: 4)

    assertEquals(2, state.currentPage)
    assertEquals(2, state.resumeAnchorPage)
    assertEquals("3 / 4", state.progressLabel)

  }
  @Test("sync page count clamps current page and anchor when count shrinks") func test10() throws {

    let state = comicsReaderState(
      initialPage: 4, initialSpreadMode: ComicSpreadMode.Double, initialResumeAnchorPage: 4)

    state.syncPageCount(pageCount: 3)

    assertEquals(2, state.currentPage)
    assertEquals(2, state.resumeAnchorPage)
    assertEquals("3 / 3", state.progressLabel)

  }
  @Test("page turn style restore respects explicit user selection") func test11() throws {

    let state = comicsReaderState()

    assertTrue(state.restorePageTurnStyleIfUnchanged(pageTurnStyle: PageTurnStyle.Curl))
    assertEquals(PageTurnStyle.Curl, state.pageTurnStyle)

    state.onPageTurnStyleChanged(pageTurnStyle: PageTurnStyle.Slide)

    assertFalse(state.restorePageTurnStyleIfUnchanged(pageTurnStyle: PageTurnStyle.Curl))
    assertEquals(PageTurnStyle.Slide, state.pageTurnStyle)

  }
  @Test("page turn style changes do not rewrite progress or resume state") func test12() throws {

    let state = comicsReaderState(
      initialPage: 3, initialResumeAnchorPage: 2, initialResumeSegment: ComicPageSegment.Full)

    state.onPageTurnStyleChanged(pageTurnStyle: PageTurnStyle.Curl)
    state.onPageTurnStyleChanged(pageTurnStyle: PageTurnStyle.Slide)

    assertEquals(3, state.currentPage)
    assertEquals(2, state.resumeAnchorPage)
    assertEquals(ComicPageSegment.Full, state.resumeSegment)
    assertEquals(nil, state.resumeScrollOffsetRatio)

  }
  @Test("state saver restores page turn style and old payloads default to slide") func test13()
    throws
  {

    let state = comicsReaderState()
    state.onPageTurnStyleChanged(pageTurnStyle: PageTurnStyle.Curl)
    let saved = saveState(state)

    let restored = try restoreState(saved)
    assertEquals(PageTurnStyle.Curl, restored.pageTurnStyle)

    let restoredOldPayload = try restoreState(
      ComicsReaderSavedState(values: Array(saved.values.prefix(19))))
    assertEquals(PageTurnStyle.Slide, restoredOldPayload.pageTurnStyle)

  }
}
@MainActor func comicsReaderState(
  initialPage: Int = 0, pageCount: Int = 6, initialReaderMode: ComicReaderMode = .paged,
  initialReadingDirection: ComicReadingDirection = .ltr,
  initialPageFitMode: ComicPageFitMode = .FitPage, initialSpreadMode: ComicSpreadMode = .Auto,
  initialPageTurnStyle: PageTurnStyle = .Slide, initialSplitWidePages: Bool = false,
  initialResumeAnchorPage: Int? = nil, initialResumeSegment: ComicPageSegment? = nil,
  initialResumeScrollOffsetRatio: Float? = nil
) -> ComicsReaderState {
  .init(
    initialPage: initialPage, pageCount: pageCount, initialReaderMode: initialReaderMode,
    initialReadingDirection: initialReadingDirection, initialPageFitMode: initialPageFitMode,
    initialSpreadMode: initialSpreadMode, initialPageTurnStyle: initialPageTurnStyle,
    initialSplitWidePages: initialSplitWidePages, initialResumeAnchorPage: initialResumeAnchorPage,
    initialResumeSegment: initialResumeSegment,
    initialResumeScrollOffsetRatio: initialResumeScrollOffsetRatio)
}
@MainActor private func saveState(_ state: ComicsReaderState) -> ComicsReaderSavedState {
  state.save()
}
@MainActor private func restoreState(_ saved: ComicsReaderSavedState) throws -> ComicsReaderState {
  try ComicsReaderState.restore(saved, pageCount: 6)
}
