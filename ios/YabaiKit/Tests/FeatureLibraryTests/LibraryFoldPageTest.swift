import CoreModel
import Foundation
import Synchronization
import Testing
@testable import FeatureLibrary

@MainActor struct LibraryFoldPageTest {
  private func book(_ id: String) -> LibraryPileBook {
    let item = ReadableItem(id: id, sourceType: .LOCAL, libraryId: "local", title: id, format: .EPUB)
    return LibraryPileBook(entry: LibraryPileEntry(item: item, progress: nil, lastReadAtEpochMillis: 0))
  }

  @Test func lastUpdateWaitsForRestAndKeepsTheChosenBook() async {
    let page = LibraryFoldPage()
    let a = book("a"), b = book("b"), c = book("c")
    page.update(LibraryPile(books: [a, b, c]))
    page.pile.turnBy(1)
    page.update(LibraryPile(books: [c]))
    page.update(LibraryPile(books: [c, a, b]))
    #expect(page.books.map(\.item.id) == ["a", "b", "c"])
    page.pile.show(1)
    for _ in 0..<100 where page.pile.settled != 2 { await Task.yield() }
    #expect(page.books.map(\.item.id) == ["c", "a", "b"])
    #expect(page.pile.settled == 2 && page.front?.item.id == "b")
    #expect(page.near() == [1, 2, 0])
    page.update(LibraryPile(books: [c, a, b.copy { $0.pageCount = 100 }]))
    #expect(page.pile.settled == 2 && page.words.last?.facts == ["Not started", "100 pages"])
    page.bookIsClosed()
    #expect(page.front?.item.id == "c")
    page.update(LibraryPile(books: [a, c, b]))
    #expect(page.front?.item.id == "a")
    #expect(page.near() == [2, 0, 1])
  }

  @Test func neighboursAndReaderReturn() {
    let page = LibraryFoldPage()
    #expect(page.near().isEmpty)
    page.update(LibraryPile(books: [book("a")]))
    #expect(page.near() == [0])
    page.update(LibraryPile(books: [book("a"), book("b")]))
    #expect(page.near() == [0, 1])
    page.pile.show(1)
    #expect(page.near() == [0, 1])
    page.update(LibraryPile(books: [book("c"), book("a")]))
    #expect(page.front?.item.id == "c")
    page.pile.turnBy(1)
    page.update(LibraryPile(books: [book("b"), book("a")]))
    page.bookIsClosed()
    #expect(page.front?.item.id == "b" && !page.pile.isMoving)
  }

  @Test func readingOrderOverridesReadButKeepsDetails() {
    let actions = Mutex<[String]>([])
    let page = LibraryFoldPage(
      read: { item in actions.withLock { $0.append("read " + item.id) } },
      details: { item in actions.withLock { $0.append("details " + item.id) } })
    let a = book("a")
    let order = LibraryReadingOrderCard(
      item: a.item, progress: nil, overline: "Next", readLabel: "Resume order", thenLine: nil,
      onRead: { actions.withLock { $0.append("order") } }, onOpenList: {})
    page.readFront()
    page.update(LibraryPile(books: [a]))
    page.readFront()
    page.update(LibraryPile(books: [a.copy { $0.order = order }]))
    page.readFront()
    page.showDetails()
    #expect(page.words.first?.action == "Resume order")
    let recorded = actions.withLock { $0 }
    #expect(recorded == ["read a", "order", "details a"])
  }

  @Test func measuresOpenHeightUntilSelectionEndsAndTracksContent() {
    let page = LibraryFoldPage()
    let size = CGSize(width: 390, height: 797)
    page.measure(size: size, statusBar: 47, fontScale: 1)
    #expect(page.metrics.cover == .zero)
    page.update(LibraryPile(isLoading: true))
    let open = libraryFoldMetrics(width: 390, height: 844, statusBar: 47, fontScale: 1)
    #expect(page.metrics == open && page.isLoading)
    page.update(LibraryPile(books: [book("a")], isLoading: true))
    #expect(!page.isLoading)
    page.fold.held = true
    let smaller = CGSize(width: 390, height: 650)
    page.measure(size: smaller, statusBar: 47, fontScale: 1)
    #expect(page.metrics == open && page.fold.range == open.range)
    page.fold.held = false
    page.measure(size: smaller, statusBar: 47, fontScale: 1)
    #expect(page.metrics.cover.height < open.cover.height)
    page.update(LibraryPile())
    #expect(page.metrics.cover == .zero && page.fold.range == page.metrics.range)
  }
}
