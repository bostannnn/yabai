import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryScrollRestoreTest {
  private let saved = LibraryScrollPosition(index: 500, offset: 12)

  @Test("a fresh pager with no items yet waits instead of settling on the clamped spot")
  func test0() throws {
    libraryAssertEqual(
      LibraryScrollRestoreStep.Wait,
      libraryScrollRestoreStep(saved: saved, gridItemCount: 1, isLoading: true, canLoadMore: true))
  }

  @Test("a saved index past the first pages loads more until the grid can reach it") func test1()
    throws
  {
    // Last read / Date added page without placeholders: the first load is about 180 roots.
    libraryAssertEqual(
      LibraryScrollRestoreStep.LoadMore,
      libraryScrollRestoreStep(
        saved: saved, gridItemCount: 181, isLoading: false, canLoadMore: true))
    libraryAssertEqual(
      LibraryScrollRestoreStep.Wait,
      libraryScrollRestoreStep(saved: saved, gridItemCount: 181, isLoading: true, canLoadMore: true)
    )
    libraryAssertEqual(
      LibraryScrollRestoreStep.ScrollToSaved,
      libraryScrollRestoreStep(
        saved: saved, gridItemCount: 541, isLoading: false, canLoadMore: true))
  }

  @Test("placeholders give the full index space as soon as the first page lands") func test2()
    throws
  {
    libraryAssertEqual(
      LibraryScrollRestoreStep.ScrollToSaved,
      libraryScrollRestoreStep(
        saved: saved, gridItemCount: 2_001, isLoading: false, canLoadMore: true))
  }

  @Test("the saved slot itself must exist") func test3() throws {
    libraryAssertEqual(
      LibraryScrollRestoreStep.LoadMore,
      libraryScrollRestoreStep(
        saved: saved, gridItemCount: 500, isLoading: false, canLoadMore: true))
  }

  @Test("a view that shrank below the saved index gives up once everything is loaded") func test4()
    throws
  {
    libraryAssertEqual(
      LibraryScrollRestoreStep.GiveUp,
      libraryScrollRestoreStep(
        saved: saved, gridItemCount: 301, isLoading: false, canLoadMore: false))
  }

  @Test("after a change of picks a spot above All books' row opens at that row") func test5() throws
  {
    let top = LibraryScrollPosition(index: 0, offset: 340)
    libraryAssertEqual(
      LibraryScrollPosition(index: 1, offset: 0),
      libraryStartScrollPosition(saved: top, picksChanged: true, resultsRowIndex: 1))
    // Any other new context (a sort, the first draw) opens where $0 was left.
    libraryAssertEqual(
      top, libraryStartScrollPosition(saved: top, picksChanged: false, resultsRowIndex: 1))
  }

  @Test("a combination left further down still opens there after a change of picks") func test6()
    throws
  {
    let down = LibraryScrollPosition(index: 40, offset: 8)
    libraryAssertEqual(
      down, libraryStartScrollPosition(saved: down, picksChanged: true, resultsRowIndex: 1))
    // Docked open the shelves step aside, so the row is the first item and the top is already $0.
    let top = LibraryScrollPosition(index: 0, offset: 0)
    libraryAssertEqual(
      top, libraryStartScrollPosition(saved: top, picksChanged: true, resultsRowIndex: 0))
  }

  @Test(
    "a new context counts as a change of picks only when its picks differ from the last context's")
  func test7() throws {
    let japan = LibraryFilterState(places: ModelStringSet(["Japan"]))
    let picks = LibraryContextPicks()
    #expect(!(picks.changedFor(contextKey: "all", filters: LibraryFilterState())))
    picks.record(contextKey: "all", filters: LibraryFilterState())
    // The picks can arrive a frame before the context they make; the context's own picks still count.
    picks.record(contextKey: "all", filters: japan)
    #expect(picks.changedFor(contextKey: "japan", filters: japan))
    picks.record(contextKey: "japan", filters: japan)
    #expect(!(picks.changedFor(contextKey: "japan", filters: japan)))
    #expect(!(picks.changedFor(contextKey: "japan-by-title", filters: japan)))
  }
}
