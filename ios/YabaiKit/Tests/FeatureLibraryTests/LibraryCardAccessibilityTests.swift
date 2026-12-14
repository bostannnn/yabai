import CoreModel
import SwiftUI
import Testing

@testable import FeatureLibrary

@MainActor struct LibraryCardAccessibilityTests {
  @Test func coverOnlyCardRetainsBadgesAndSelectionWhenTheCaptionIsHidden() {
    let item = screenItem()
    func details(_ selection: Bool?) -> String {
      LibraryCoverActionCard(
        item: item, title: item.title, coverImageUrlProvider: { _, _ in nil },
        isDownloaded: true, isRead: true, showTitle: false,
        supportingText: "", trailingText: "3 issues", rating: ratingBadgeState(9),
        selection: selection, onClick: {}
      ).spokenDetails
    }
    #expect(details(nil) == "3 issues, Read, Downloaded, Rated 4.5")
    #expect(details(false) == "3 issues, Read, Downloaded, Rated 4.5, Not selected")
    // The native selected trait supplies the positive state.
    #expect(details(true) == details(nil))
  }

  @Test func addBooksCanSelectAnItemThatCannotBeDownloaded() {
    let first = screenItem("a"), second = screenItem("b")
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "grid", items: [first, second])
    input.actionContext.downloadableItemIds = [first.id]
    let grid = LibraryScreenState(input: input)
    grid.startSelection(item: first)
    let blocked = LibraryGridCoverCard(item: second, state: grid).model
    #expect(blocked.selectionUnavailable)
    #expect(blocked.menu.isEmpty)
    grid.tap(second)
    #expect(grid.selectedIds == [first.id])

    input.selectAnyItem = true
    input.addingToList = "Favourites"
    let adding = LibraryScreenState(input: input)
    adding.restoreSelection([first.id])
    let available = LibraryGridCoverCard(item: second, state: adding).model
    #expect(!available.selectionUnavailable && available.selection == false)
    #expect(available != blocked)
    adding.tap(second)
    #expect(LibraryGridCoverCard(item: second, state: adding).model.selection == true)
    adding.tap(second)
    #expect(LibraryGridCoverCard(item: second, state: adding).model.selection == false)
  }

  @Test func continueIdentifiesTheBookAndProgressAndCanGrowPastCompactHeight() throws {
    let item = screenItem("a", title: "Journey to the Centre of the Earth", format: .EPUB)
    let card = LibraryReadingCard(
      item: item, progress: .init(label: "Reading", fraction: 0.25, currentPage: 25, pageCount: 100),
      overline: "Continue reading", coverImageUrlProvider: { _, _ in nil },
      onCoverVisible: { _, _ in }, onContinue: {}, timeLeftMillis: 120_000)
    #expect(card.spokenDetails.contains(item.title))
    #expect(card.spokenDetails.contains("Page 25 of 100"))
    #expect(card.spokenDetails.contains("25% · 2 min left"))
    func height(_ size: DynamicTypeSize) throws -> Int {
      let rendered = ImageRenderer(content: card.frame(width: 320).dynamicTypeSize(size))
      return try #require(rendered.cgImage).height
    }
    let compact = try height(.large)
    let enlarged = try height(.accessibility3)
    #expect(compact == Int(LibraryReadingCardDefaults.height))
    #expect(enlarged > compact)
  }
}
