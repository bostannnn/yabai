import CoreModel
import Foundation
import Synchronization
import Testing
@testable import FeatureLibrary

func slice56Book(_ id: String = "1", source: SourceType = .GRIMMORY) -> ReadableItem {
  .init(id: "\(source.rawValue):item:\(id)", sourceType: source, libraryId: "library:books", remoteId: id,
    title: "The Salt Orchard", format: .EPUB, description: "<p>A harvest that never ends.</p>",
    bookMetadata: .init(author: "Mira Kalden", genres: ["Fantasy"], languages: ["English"]))
}
@MainActor struct LibraryBookPageTest {
  @Test func relatedBooksRestoreThePreviousVisitOnlyWhilePresented() {
    let first = slice56Book()
    let second = slice56Book("2")
    let state = LibraryBookPageState()
    state.open(first)
    state.scrollOffset = 420
    state.expandable.saved.expanded = true
    state.unfoldedRows[.GENRE] = ["Fantasy"]
    state.showRelated(second)
    #expect(state.scrollOffset == 0)
    #expect(state.unfoldedRows.isEmpty)
    state.scrollOffset = 300
    state.showRelated(first)
    #expect(!state.expandable.saved.expanded)
    state.back()
    #expect(state.scrollOffset == 300)
    state.back()
    #expect(state.scrollOffset == 420)
    #expect(state.expandable.saved.expanded)
    #expect(state.unfoldedRows[.GENRE] == ["Fantasy"])
    state.close()
    state.open(first)
    #expect(state.scrollOffset == 0)
    #expect(!state.expandable.saved.expanded)
    #expect(state.unfoldedRows.isEmpty)
  }

  @Test func pinnedActionKeepsTheFullPositionForVoiceOverAndUsesKnownPages() {
    let book = slice56Book()
    var summary = ItemProgressSummary(label: "33%", fraction: 0.33, currentPage: 225, pageCount: 684)
    let state = LibraryBookPageState()
    state.open(book)
    func publish() {
      state.update(sourceItems: [book], actionContext: .init(progressByItemId: [book.id: summary]))
    }
    publish()
    #expect(state.primaryDisplayLabel == "Continue · page 225")
    #expect(state.primaryLabel == "Continue · page 225 of 684")
    summary.chapter = 4
    summary.chapterCount = 10
    publish()
    #expect(state.primaryDisplayLabel == "Continue · chapter 4 of 10")
    summary.isFinished = true
    publish()
    #expect(state.primaryDisplayLabel == "Read again")
  }

  @Test func downloadsOpensOnlyAfterTheOriginatingBookDismisses() {
    let book = slice56Book()
    var events: [String] = []
    let state = LibraryBookPageState(actionContext: .init(locallyAvailableItemIds: [book.id]),
                                     onDismiss: { events.append("book dismissed") })
    state.open(book)
    #expect(!state.actions.contains(.onDevice))
    state.onDownloads = { events.append("downloads") }
    #expect(state.actions.contains(.onDevice))
    state.perform(.onDevice)
    #expect(state.openingDownloads && state.item == book && events.isEmpty)
    state.finishDismissal()
    state.finishDismissal()
    #expect(events == ["book dismissed", "downloads"])
    state.open(book)
    state.update(sourceItems: [book], actionContext: .init(locallyAvailableItemIds: [book.id],
                                                          downloadingItemIds: [book.id]))
    state.perform(.onDevice)
    #expect(!state.openingDownloads && !state.actions.contains(.onDevice))
    #expect(state.actions.contains(.downloading) && !LibraryBookPageAction.downloading.enabled)
  }

  @Test func moodOpensTheMoodFilterWithoutReclassifyingTags() {
    var book = slice56Book()
    book.bookMetadata?.tags = ["Illustrated"]
    book.bookMetadata?.moods = ["Dark", "Hopeful", "dark"]
    var filtered: LibraryBrowseChip?
    let state = LibraryBookPageState(onFilterByTag: { filtered = $0 })
    state.open(book)
    let rows = state.tagRows(sorting: .init())
    #expect(rows.map(\.row) == [.GENRE, .ABOUT, .MOOD])
    #expect(rows.last?.values == ["Dark", "Hopeful"])
    state.sortTag(row: .MOOD, value: "Dark", context: .Empty)
    #expect(state.tagSheet == nil)
    state.filterByTag(.init(row: .MOOD, value: "Dark"))
    #expect(filtered == .init(row: .MOOD, value: "Dark"))
    #expect(!state.isPresented)
  }

  @Test func addedPinnedTitleFollowsHeroVisibilityAndResetsBetweenBooks() throws {
    let book = slice56Book()
    let state = LibraryBookPageState()
    state.open(book)
    #expect(state.headerTitle == nil)
    state.heroTitleAboveViewport = true
    let hero = try #require(try state.pageText())
    #expect(state.headerTitle == hero.title)
    state.heroTitleAboveViewport = false
    #expect(state.headerTitle == nil)
    state.heroTitleAboveViewport = true
    state.showRelated(slice56Book("2"))
    #expect(state.headerTitle == nil)
    state.heroTitleAboveViewport = true
    state.back()
    #expect(state.headerTitle == nil)
    state.heroTitleAboveViewport = true
    state.close()
    state.open(book)
    #expect(state.headerTitle == nil)
  }
  @Test func pageShowsTheBookAndRunsItsActions() throws {
    let book = slice56Book()
    let downloaded = Mutex<ReadableItem?>(nil)
    let markedRead = Mutex<Bool?>(nil)
    var filtered: LibraryBrowseChip?
    var opened: ReadableItem?
    let state = LibraryBookPageState(relatedPool: [book], actionContext: .init(downloadableItemIds: [book.id],
      onDownloadItem: { item in downloaded.withLock { $0 = item } },
      onSetReadStatus: { _, read in markedRead.withLock { $0 = read } }),
      onOpen: { opened = $0 }, onFilterByTag: { filtered = $0 })
    state.open(book)
    let text = try #require(try state.pageText())
    #expect(text.title == "The Salt Orchard")
    #expect(text.creators == "Mira Kalden")
    #expect(text.description == "A harvest that never ends.")
    #expect(text.facts.contains { $0.label == "Language" && $0.value == "English" })
    #expect(state.tagRows(sorting: .init()).contains { $0.row == .GENRE && $0.values.contains("Fantasy") })
    #expect(state.actions.map(\.label) == ["Mark finished", "Download"])
    state.perform(.download); state.perform(.markFinished)
    state.filterByTag(.init(row: .GENRE, value: "Fantasy"))
    #expect(downloaded.withLock { $0 } == book)
    #expect(markedRead.withLock { $0 } == true)
    #expect(filtered == .init(row: .GENRE, value: "Fantasy"))
    #expect(opened == nil)
    #expect(!state.isPresented)
  }
  @Test func startReadingOpensTheBook() {
    let book = slice56Book(); var opened: ReadableItem?
    let state = LibraryBookPageState(relatedPool: [book], onOpen: { opened = $0 })
    state.open(book)
    #expect(state.primaryLabel == "Start reading")
    state.openPrimary()
    #expect(opened == book)
    #expect(!state.isPresented)
  }
}
