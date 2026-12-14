import CoreModel
import FeatureLibrary
import Foundation
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibraryShelves

@MainActor struct LoopShelvesTests {
  @Test func activeCardKeepsItsShelfPositionAndTabSurvivesRefresh() {
    let books = ["a","b","c"].map { shelfComic($0) }
    let entries = books.map { ContinueReadingShelfItem(item: $0, progress: shelfProgress(fraction: 0.3)) }
    let zone = LibraryShelvesZoneState(state: .init(continueReading: entries,
      recentlyFinished: [.init(item: shelfComic("z"), progress: shelfProgress(fraction: 1, isFinished: true))]))
    #expect(zone.cardItem == books.first)
    #expect(zone.stripItems == books)
    zone.select(.RecentlyFinished)
    #expect(zone.stripItems == [shelfComic("z")])
    zone.update(browseContextKey: zone.browseContextKey, state: zone.shelves)
    #expect(zone.selectedShelf == .RecentlyFinished)
    zone.update(browseContextKey: "single", state: .init(continueReading: Array(entries.prefix(1))))
    #expect(zone.cardItem == books.first && zone.stripItems == [books[0]])
    zone.update(browseContextKey: "empty", state: .init())
    #expect(zone.cardItem == nil && zone.selectedShelf == nil)
  }

  @Test func continueCardRendersAtPhoneAndPaneWidths() throws {
    let item = shelfBook(id: "test", title: "The Salt Orchard", author: "Mira Kalden", series: "", addedAtEpochMillis: 0)
    let card = LibraryReadingCard(item: item, progress: .init(label: "Resume", fraction: 0.33, currentPage: 66, pageCount: 200),
      overline: "Continue reading", coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in }, onContinue: {},
      timeLeftMillis: 3_600_000)
    for pane in [false, true] {
      let width: CGFloat = pane ? 288 : 358
      let view = LoopReadingCard(card).environment(\.loopReadingPane, pane)
        .frame(width: width).appTheme(DesignTokens.graphite)
      let image = try #require(ImageRenderer(content: view).cgImage)
      #expect(image.width == Int(width))
      #expect(image.height >= 160)
    }
  }
}
