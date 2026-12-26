import CoreModel
import SwiftUI
import Testing
import YabaiUI

@testable import FeatureLibrary

@MainActor struct LibraryCardAccessibilityTests {
  @Test func recentTilesUseReadStateRegardlessOfResumeLabel() throws {
    let book = slice55Book()
    func height(_ label: String) throws -> Int {
      let state = LibrarySearchPanelState(query: "", source: .GRIMMORY, sourceItems: [book], results: [book],
        progress: [book.id: .init(label: label, fraction: 0.5, lastReadAtEpochMillis: 1)])
      let view = LibrarySearchPanelResults(state: state).frame(width: 350)
      return try #require(ImageRenderer(content: view).cgImage).height
    }
    let short = try height("50%")
    #expect(try height("Resume from saved location") == short)
    #expect(try height("Resume on page 19 of 40") == short)
  }

  @Test func onlyUnavailableRemoteIssuesFadeAndAnnounceTheirState() {
    let item = screenItem()
    var context = LibraryItemActionContext()
    #expect(!context.isOutOfReach(item: item))
    context.sourceUnreachable = true
    #expect(context.isOutOfReach(item: item))
    #expect(!context.isOutOfReach(item: screenItem(source: .LOCAL)))
    #expect(!context.isOutOfReach(item: screenItem(issues: 1)))
    let card = LibraryCoverActionCard(item: item, title: item.title, coverImageUrlProvider: { _, _ in nil },
                                     outOfReach: context.isOutOfReach(item: item), onClick: {})
    #expect(card.reachabilityOpacity == 0.6)
    let available = LibraryCoverActionCard(item: item, title: item.title, coverImageUrlProvider: { _, _ in nil }, onClick: {})
    #expect(available.reachabilityOpacity == 1)
    #expect(card.spokenDetails == "Not on this device")
    context.locallyAvailableItemIds = [item.id]
    #expect(!context.isOutOfReach(item: item))
  }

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
    let loop = LoopReadingCard(card).frame(width: 320)
    let regular = try #require(ImageRenderer(content: loop.dynamicTypeSize(.large)).cgImage)
    let large = try #require(ImageRenderer(content: loop.dynamicTypeSize(.accessibility1)).cgImage)
    #expect(large.height > regular.height)
    #expect(LoopReadingLayout.authorPlaceGap == 12)
  }
}
