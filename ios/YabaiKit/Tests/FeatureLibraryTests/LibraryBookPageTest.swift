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
