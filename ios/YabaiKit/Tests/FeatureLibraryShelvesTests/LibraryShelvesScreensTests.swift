import CoreModel
import FeatureLibrary
import Foundation
import SwiftUI
import Synchronization
import Testing
import YabaiUI

@testable import FeatureLibraryShelves

private func shelfComic(_ id: String, issue: String? = nil) -> ReadableItem {
  .init(
    id: "kavita:item:\(id)", sourceType: .KAVITA, libraryId: "kavita:library:comics", remoteId: id,
    title: "Akira \(issue ?? id)", format: .CBZ,
    comicMetadata: .init(series: "Akira", issueTitle: issue ?? "Issue \(id)", issueNumber: id))
}
private func shelfProgress(_ page: Int = 3) -> ItemProgressSummary {
  .init(
    label: "Resume on page \(page)", fraction: Float(page) / 10, currentPage: page, pageCount: 10,
    lastReadAtEpochMillis: 100)
}
private func shelfState(chapter: Int = 7, page: Int = 3) -> LibraryShelvesState {
  .init(continueReading: [
    .init(
      item: shelfComic("chapter-\(chapter)", issue: "Chapter \(chapter)"),
      progress: shelfProgress(page))
  ])
}
@MainActor private func slotPixels(_ state: LibraryShelvesTopSlotState) throws -> Data {
  let view = VStack(spacing: 0) {
    LibraryShelvesTopSlot(
      state: state, coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in })
    Text("Grid item")
  }.frame(width: 361)
  let image = try #require(ImageRenderer(content: view).cgImage)
  return try #require(image.dataProvider?.data) as Data
}
private func shelfPixelDifference(_ a: Data, _ b: Data) -> Int {
  a.count == b.count ? zip(a, b).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) } : Int.max
}
private final class ShelfManualClock: Sendable {
  let time = Mutex<Int64>(0)
  func sleep(_ milliseconds: Int64) async throws {
    try Task.checkCancellation()
    time.withLock { $0 += milliseconds }
    await Task.yield()
  }
}
@MainActor struct LibraryShelvesTopSlotTest {
  @Test func loading_top_slot_keeps_placeholder_stable() async throws {
    let state = LibraryShelvesTopSlotState(
      shouldReserveSlot: true, zone: .init(state: .placeholderLoading()))
    #expect(state.presentation == .placeholder)
    let before = try slotPixels(state)
    try await ShelfManualClock().sleep(1_000)
    #expect(state.presentation == .placeholder)
    #expect(before.count == (try slotPixels(state)).count)  // Pulse may change alpha; its footprint stays fixed.
  }
  @Test func reading_card_shows_issue_title_and_page() throws
  {
    let zone = LibraryShelvesZoneState(state: shelfState())
    let item = try #require(zone.cardItem)
    #expect(item.libraryPrimaryText() == "Akira")
    let card = LibraryReadingCard(
      item: item, progress: zone.cardProgress, overline: "Continue reading",
      coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in }, onContinue: {})
    #expect(card.lines == ["Chapter 7 · Page 3 of 10"])
    #expect(card.barLabel == "30%")
    #expect(try #require(ImageRenderer(content: LoopReadingCard(card).frame(width: 361)).cgImage).height > 160)
  }
  @Test func stackedReadingCardReservesSpaceAroundMultilineAuthor() throws {
    let author = "Алексей\nКонстантинович\nТолстой"
    let chapter = "Chapter 1 of 13 · Упырь"
    func height(_ view: some View) throws -> Int {
      try #require(ImageRenderer(content: view.frame(width: 440).dynamicTypeSize(.xxxLarge)).cgImage).height
    }
    func cardHeight(_ byline: String?, _ place: String?) throws -> Int {
      let item = ReadableItem(
        id: "resume", sourceType: .GRIMMORY, libraryId: "books", remoteId: "1",
        title: "Семья вурдалака", format: .EPUB, bookMetadata: .init(author: byline))
      return try height(LoopReadingCard(LibraryReadingCard(
        item: item, progress: nil, overline: "Continue reading", coverImageUrlProvider: { _, _ in nil },
        onCoverVisible: { _, _ in }, onContinue: {}, footnote: place)))
    }
    let titleOnly = try cardHeight(nil, nil)
    let withAuthor = try cardHeight(author, nil)
    let withChapter = try cardHeight(author, chapter)
    let authorHeight = try height(Text(author).loopText(LoopReadingLayout.resumeAuthor))
    let placeHeight = try height(Text(chapter).loopText(LoopReadingLayout.resumePlace))
    // ImageRenderer rounds each of these independent measurements to whole pixels.
    #expect(abs(withAuthor - titleOnly - authorHeight - 10) <= 1)
    #expect(abs(withChapter - withAuthor - placeHeight - 12) <= 1)
  }
  @Test func loading_state_with_content_shows_placeholder_instead_of_ready_shelves() {
    let slot = LibraryShelvesTopSlotState(
      shouldReserveSlot: true, zone: .init(state: shelfState(chapter: 8, page: 4).asLoading()))
    #expect(slot.presentation == .placeholder)
    #expect(slot.presentation != .content)
  }
  @Test func empty_ready_top_slot_does_not_move_grid_content_after_delay() async throws {
    let state = LibraryShelvesTopSlotState(shouldReserveSlot: true, zone: .init(state: .init()))
    #expect(state.presentation == .absent)
    let before = try slotPixels(state)
    try await ShelfManualClock().sleep(1_000)
    #expect(state.presentation == .absent)
    #expect(shelfPixelDifference(before, try slotPixels(state)) <= 1)
  }
  @Test func loading_transition_does_not_show_stale_shelves_for_new_browse_context() throws
  {
    let zone = LibraryShelvesZoneState(
      browseContextKey: "kavita:root", state: shelfState(chapter: 9, page: 5))
    let slot = LibraryShelvesTopSlotState(shouldReserveSlot: true, zone: zone)
    #expect(slot.presentation == .content)
    #expect(zone.cardItem?.librarySecondaryText() == "Chapter 9")
    #expect(zone.cardProgress?.currentPage == 5)
    zone.update(
      browseContextKey: "kavita:collection:42", state: shelfState(chapter: 9, page: 5).asLoading())
    #expect(slot.presentation == .placeholder)
    #expect(slot.presentation != .content)
  }
}
@MainActor struct LibraryShelvesZoneActionsTest {
  @Test func readingCardDetailsOpensTheBookPage()
  {
    let item = shelfComic("continue-1")
    let opened = Mutex<ReadableItem?>(nil)
    let context = LibraryItemActionContext(onOpenItemPage: { item in opened.withLock { $0 = item } }
    )
    let state = LibraryShelvesZoneState(
      state: .init(continueReading: [.init(item: item, progress: shelfProgress())]),
      actionContext: context)
    let card = LibraryReadingCard(
      item: item, progress: state.cardProgress, overline: "Continue reading",
      coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in }, onContinue: {})
    #expect(card.headline.hasPrefix("Continue reading"))
    #expect(state.cardItem == item)
    #expect(state.tabs.map(\.0) == [.InProgress])
    state.openReadingCardDetails()
    #expect(opened.withLock { $0 } == item)
  }
  @Test func shelfTabsSwitchTheStrip() {
    let finished = shelfComic("finished-1")
    let strip = shelfComic("strip")
    let state = LibraryShelvesZoneState(
      state: .init(
        continueReading: [
          .init(item: shelfComic("card"), progress: shelfProgress()),
          .init(item: strip, progress: shelfProgress()),
        ],
        recentlyFinished: [
          .init(
            item: finished,
            progress: .init(
              label: "Finished", fraction: 1, lastReadAtEpochMillis: 100, isFinished: true))
        ]))
    #expect(state.stripItems == [strip])
    #expect(!state.stripItems.contains(finished))
    state.select(.RecentlyFinished)
    #expect(state.stripItems == [finished])
    #expect(!state.stripItems.contains(strip))
  }
}
@MainActor struct LibraryShelvesScreensAddedTests {
  @Test func added_current_kotlin_reading_card_text_and_details() throws {
    let opened = Mutex<ReadableItem?>(nil)
    let zone = LibraryShelvesZoneState(
      state: shelfState(),
      actionContext: .init(onOpenItemPage: { item in opened.withLock { $0 = item } }))
    let item = try #require(zone.cardItem)
    let card = LibraryReadingCard(
      item: item, progress: zone.cardProgress, overline: "Continue reading",
      coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in }, onContinue: {},
      nowMillis: 100)
    #expect(item.libraryPrimaryText() == "Akira")
    #expect(card.lines == ["Chapter 7 · Page 3 of 10"])
    #expect(card.barLabel == "30%")
    #expect(card.headline.hasPrefix("Continue reading"))
    #expect(zone.tabs.map(\.0) == [.InProgress])
    zone.openReadingCardDetails()
    #expect(opened.withLock { $0 } == item)
    #expect(try #require(ImageRenderer(content: card.frame(width: 361)).cgImage).height == 160)
  }
  @Test func added_current_kotlin_loading_transition() throws {
    let zone = LibraryShelvesZoneState(browseContextKey: "kavita:root", state: shelfState())
    let slot = LibraryShelvesTopSlotState(shouldReserveSlot: true, zone: zone)
    #expect(slot.presentation == .content)
    #expect(zone.cardItem?.libraryPrimaryText() == "Akira")
    let before = try slotPixels(slot)
    zone.update(browseContextKey: "kavita:collection:42", state: shelfState().asLoading())
    #expect(slot.presentation == .placeholder)
    #expect(shelfPixelDifference(before, try slotPixels(slot)) > 1)
  }
  @Test func addedSmallShelfCoverSlotIs96By144() throws {
    // Render the shelf's shared card without the metadata below the cover.
    let item = shelfComic("small")
    let card = LibraryCoverActionCard(
      item: item, title: item.title, coverImageUrlProvider: { _, _ in nil },
      showTitle: false, onClick: {}
    ).frame(width: ShelfCoverLayout().width)
    let rendered = try #require(ImageRenderer(content: card).cgImage)
    #expect(rendered.width == 96 && rendered.height == 144)
  }
  @Test func added_small_strip_and_saved_selection_see_all_seam() throws {
    #expect(ShelfCoverLayout().width == 96)
    let state = LibraryShelvesZoneState(
      state: .init(
        recentlyFinished: (0..<20).map {
          .init(item: shelfComic(String($0)), progress: shelfProgress())
        }))
    var opened: LibraryShelfBrowserKind?
    state.onBrowseShelf = { opened = $0 }
    state.select(.RecentlyFinished)
    state.seeAll()
    #expect(opened == .RecentlyFinished)
    #expect(state.stripItems.count == 12)
    let saved = try JSONDecoder().decode(
      LibraryShelvesSavedState.self, from: JSONEncoder().encode(state.saved))
    #expect(saved.selectedTabName == "Finished")
    let order = LibraryReadingOrderCard(
      item: shelfComic("order"), progress: nil, overline: "Next", readLabel: "Read", thenLine: nil,
      onRead: {}, onOpenList: {})
    let withOrder = LibraryShelvesZoneState(
      state: shelfState(), actionContext: .init(readingOrderCard: order))
    #expect(withOrder.cardItem == order.item)
    #expect(withOrder.cardProgress == nil)  // Do not substitute the unrelated continue-reading progress.

    state.update(browseContextKey: "new", state: shelfState())
    #expect(state.saved.selectedTabName == "InProgress")
  }
  @Test func added_cover_generation_reruns_shelf_prefetch_and_excludes_local() async throws {
    let prefetch = LibraryShelvesPreviewCoverPrefetcher()
    let shelves = shelfState()
    var signaled: [String] = []
    let clock = ShelfManualClock()
    for generation: Int64 in [0, 0, 1] {
      try await prefetch.run(
        context: "home", state: shelves, generation: generation, variant: .Grid,
        key: { item, _ in "\(item.id):\(generation)" },
        visible: { item, _ in signaled.append(item.id) }, sleep: clock.sleep)
    }
    #expect(signaled == [shelves.continueReading[0].item.id, shelves.continueReading[0].item.id])
    let local = ReadableItem(
      id: "local:1", sourceType: .LOCAL, libraryId: "local", title: "Local", format: .EPUB)
    try await prefetch.run(
      context: "local",
      state: .init(continueReading: [.init(item: local, progress: shelfProgress())]), generation: 1,
      variant: .Grid,
      key: { _, _ in "local" }, visible: { item, _ in signaled.append(item.id) }, sleep: clock.sleep
    )
    #expect(signaled.count == 2)
  }
}
