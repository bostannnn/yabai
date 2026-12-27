import CoreModel
import Testing
@testable import FeatureLibrary

struct LibraryFoldListTest {
  @Test func inProgressUsesViewCountsAndTogglesOnlyTheView() throws {
    let base = LibraryFilterState(authors: ["Oona Fitch"])
    let other = base.withView(.Library("books"), source: .KAVITA)
    #expect(libraryInProgress(source: .KAVITA, filters: other, viewCounts: [.InProgress: 1], onPile: 4) == nil)
    let button = try #require(libraryInProgress(
      source: .KAVITA, filters: other, viewCounts: [:], onPile: 3))
    #expect(button.count == 3 && !button.shown)
    #expect(button.filters == base.withView(.InProgress, source: .KAVITA))
    let back = try #require(libraryInProgress(
      source: .KAVITA, filters: button.filters, viewCounts: [.InProgress: 0], onPile: 3))
    #expect(back.count == 0 && back.shown)
    #expect(back.filters == base)
  }

  @Test func savedRowsWinThenPreviousWindowThenLowWindow() {
    let up = LibraryScrollPosition(index: 1)
    let row = LibraryScrollPosition(index: 7, offset: 45)
    let window = LibraryScrollPosition(offset: 60)
    #expect(libraryFoldStart(saved: row, before: window, startsUp: true) == row)
    #expect(libraryFoldStart(saved: up, before: window, startsUp: false) == up)
    #expect(libraryFoldStart(saved: window, before: row, startsUp: false) == up)
    #expect(libraryFoldStart(saved: .init(), before: window, startsUp: true) == window)
    #expect(libraryFoldStart(saved: window, before: nil, startsUp: false) == window)
    #expect(libraryFoldStart(saved: window, before: nil, startsUp: true) == up)
  }
}
