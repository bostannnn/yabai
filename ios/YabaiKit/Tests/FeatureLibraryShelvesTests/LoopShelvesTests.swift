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
  @Test func finishedWithoutARecordedDateUsesTheStatus() {
    for time: Int64 in [0, -1] {
      #expect(shelfFinished(time).tileMetaText(nowEpochMillis: 1_798_000_000_000) == "Finished")
    }
  }

  @Test func upNextNamesThePreviousBookOrComicIssue() {
    let next = shelfBook(id: "next", title: "At Dawn", author: "Mira", series: "Shore", addedAtEpochMillis: 0)
    let book = shelfBook(id: "book", title: "Low Tide", author: "Mira", series: "Shore", addedAtEpochMillis: 0)
    let comic = ReadableItem(id: "comic", sourceType: .LOCAL, libraryId: "local", title: "Star Courier 4",
      format: .CBZ, comicMetadata: .init(series: "Star Courier", issueTitle: "Flight", issueNumber: "4"))
    func caption(after previous: ReadableItem) -> String {
      NextInSeriesShelfItem(item: next, currentItem: previous, lastActivityAtEpochMillis: 10).tileMetaText()
    }
    #expect(caption(after: book) == "After Low Tide")
    #expect(caption(after: comic) == "After Flight")
    #expect(caption(after: shelfComic("2")) == "After Star Courier 2")
  }

  @Test func eachShelfRestoresItsOwnLeadingJacket() {
    let books = ["a", "b", "c", "d", "e"].map { shelfComic($0) }
    let entries = books.map { ContinueReadingShelfItem(item: $0, progress: shelfProgress(fraction: 0.3)) }
    let next = books.map { NextInSeriesShelfItem(item: $0, currentItem: books[0], lastActivityAtEpochMillis: 10) }
    let finished = books.map { RecentlyFinishedShelfItem(item: $0, progress: shelfProgress(fraction: 1, isFinished: true)) }
    let shelves = LibraryShelvesState(continueReading: entries, nextInSeries: next, recentlyFinished: finished)
    let zone = LibraryShelvesZoneState(state: shelves)
    #expect(zone.tabs.map(\.0) == [.InProgress, .UpNext, .Finished])
    #expect(zone.tabs.map(\.1) == [5, 5, 5])
    for (index, tab) in LibraryShelfTab.allCases.enumerated() {
      zone.select(tab.browserKind)
      zone.rememberLeadingJacket(textKey(books[index].id), for: tab)
    }
    zone.rememberLeadingJacket(nil, for: .Finished)
    zone.update(browseContextKey: zone.browseContextKey, state: shelves)
    for (index, tab) in LibraryShelfTab.allCases.enumerated() {
      zone.select(tab.browserKind)
      #expect(zone.leadingJacket(for: tab) == textKey(books[index].id))
    }
    zone.update(browseContextKey: "another-library", state: shelves)
    #expect(zone.leadingJacket(for: .InProgress) == nil)
  }

  @Test func shortShelfFitsWholeCoversAndLongShelfScrolls() {
    let available: CGFloat = 402 - 2 * AppLayout.gutter
    let small = shelfJacketWidth(available: available, count: 3)
    #expect(abs(3 * small + 2 * LoopReadingLayout.shelfColumnGap - available) < 0.01)
    #expect(shelfJacketWidth(available: available, count: 1) == 135)
    #expect(shelfJacketWidth(available: available, count: 12) == 135)
    #expect(shelfJacketWidth(available: 288, count: 3) >= 96)
    let large = shelfJacketWidth(available: available, count: 3, largeText: true)
    #expect(large > small && 2 * large + LoopReadingLayout.shelfColumnGap <= available)
  }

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

  @Test func phoneCardFollowsTheJacketAndGrowsForDynamicType() throws {
    let item = shelfBook(id: "test", title: "Signal Flags", author: "", series: "", addedAtEpochMillis: 0)
    let card = LibraryReadingCard(item: item, progress: .init(label: "Resume", fraction: 0.3, currentPage: 12, pageCount: 40),
      overline: "Continue reading", coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in }, onContinue: {})
    func height(_ type: DynamicTypeSize) throws -> Int {
      let view = LoopReadingCard(card).frame(width: 402 - 2 * AppLayout.gutter)
        .dynamicTypeSize(type).appTheme(DesignTokens.graphite)
      return try #require(ImageRenderer(content: view).cgImage).height
    }
    let standard = try height(.large)
    let jacket = LoopReadingLayout.jacketWidth / CGFloat(LibraryCoverAspectRatio)
    #expect(abs(CGFloat(standard) - jacket - AppLayout.sectionGap) <= 1)
    #expect(try height(.accessibility3) > standard)
  }

  @Test func longTitleAndPaceReflowOnNarrowPhones() throws {
    let title = "The Complete and Unabridged History of the Salt Orchard"
    let item = shelfBook(id: "long", title: title, author: "Mira Kalden and Rowan North", series: "", addedAtEpochMillis: 0)
    let card = LibraryReadingCard(item: item, progress: .init(label: "Resume", fraction: 0.33, currentPage: 66, pageCount: 200),
      overline: "Continue reading", coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in }, onContinue: {},
      timeLeftMillis: 3_900_000)
    #expect(card.barLabel == "33% · 1 h 5 min left")
    let width: CGFloat = 375 - 2 * AppLayout.gutter
    func image(_ type: DynamicTypeSize) throws -> CGImage {
      let view = LoopReadingCard(card).frame(width: width).dynamicTypeSize(type).appTheme(DesignTokens.graphite)
      return try #require(ImageRenderer(content: view).cgImage)
    }
    let standard = try image(.large)
    let large = try image(.accessibility3)
    #expect(standard.width == Int(width) && large.width == standard.width)
    #expect(large.height > standard.height)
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
