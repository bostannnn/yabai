#if os(macOS)
import AppKit
#endif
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

  #if os(macOS)
  @Test func tabletShelfFitsFourCoversPerRow() throws {
    let entries = ["The Salt Orchard", "Winter Birds", "Blue Mountain", "Juniper", "Low Tide",
                   "In the City", "A Summer Atlas", "Night Crossing", "Ochre"].map { title in
      ContinueReadingShelfItem(
        item: shelfBook(id: title, title: title, author: "Mira Kalden", series: "", addedAtEpochMillis: 0),
        progress: shelfProgress(fraction: 0.33))
    }
    func pane(_ count: Int) throws -> CGImage {
      let state = LibraryShelvesZoneState(state: .init(continueReading: Array(entries.prefix(count))))
      let view = LibraryShelvesZone(state: state, coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in })
        .environment(\.loopReadingPane, true).environment(\._accessibilityReduceMotion, true)
        .frame(width: 350).background(DesignTokens.graphite.colors.background.color)
        .appTheme(DesignTokens.graphite)
      return try #require(ImageRenderer(content: view).cgImage)
    }
    let oneRow = try pane(4)
    let twoRows = try pane(8)
    #expect(oneRow.width == 350 && twoRows.width == 350)
    #expect(try pane(3).height == oneRow.height)
    #expect(try pane(5).height == twoRows.height)
    #expect(twoRows.height > oneRow.height)
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent(".build/tablet-shelf.png")
    let data = try #require(NSBitmapImageRep(cgImage: twoRows).representation(using: .png, properties: [:]))
    try data.write(to: file)
  }
  #endif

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
