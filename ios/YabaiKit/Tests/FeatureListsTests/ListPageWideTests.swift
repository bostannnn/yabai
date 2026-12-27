import CoreModel
import FeatureLibrary
import SwiftUI
import Synchronization
import Testing
import YabaiUI
@testable import FeatureLists

@MainActor struct ListPageWideTests {
  private func page(_ kind: UserListKind = .User) throws -> UserListPageState {
    var list = testList(kind: kind, entries: ["a", "b", "c", "d", "e"].enumerated().map { entry($0.element, $0.offset) })
    if kind == .Smart { list.smart = .init(rules: .init()) }
    return try UserListPageState(list: list, books: list.books(items("a", "b", "c", "d", "e"),
      ["a": finished(), "b": started(1)]), canSelect: true, onOpenBook: { _ in }, onEdit: {},
      onAddBooks: {}, onFilters: { _ in })
  }

  @Test func introductionAndCountFollowDifferentSetsOfBooks() throws {
    let state = try page()
    let intro = ListIntroduction(state: state)
    #expect(intro.editTitle == "Edit")
    #expect(intro.line == "Your list · Kavita · 1 read")
    #expect(state.headingCount == "5")
    try state.setNarrowing(.init(readingStatuses: [.IN_PROGRESS]))
    #expect(state.headingCount == "1 of 5")
    #expect(intro.line == "Your list · Kavita · 1 read")
    #expect(try ListIntroduction(state: page(.Smart)).editTitle == "Change filters")
    #expect(try ListIntroduction(state: page(.Stalled)).editTitle == nil)
    #expect(try ListIntroduction(state: page(.ServerMagicShelf)).editTitle == nil)
  }

  @Test func readingAndDetailsUseTheListAndTheBookPage() async throws {
    let state = try page()
    var read: UserListBook?
    state.onOpenBook = { read = $0 }
    let details = Mutex<String?>(nil)
    let context = LibraryItemActionContext(onOpenItemPage: { item in details.withLock { $0 = item.id } })
    let pane = state.pane
    pane.connect(state, context: context)
    let request = ListPileRequest(name: textKey(state.list.name), books: state.books,
                                  library: .init(pages: ["b": 252]))
    await pane.load(request)
    #expect(pane.page.books.map(\.item.id) == ["b", "c", "d", "e", "a"])
    #expect(pane.page.front?.pageCount == 252)
    pane.page.pile.show(2)
    pane.page.readFront()
    pane.page.showDetails()
    #expect(read?.entry.itemId == "d")
    #expect(details.withLock { $0 } == "d")
    let book = try #require(read)
    let actions = state.bookMenu(book, context: context, onDeleteImported: nil)
    try #require(actions.first { $0.title == "Select" }).action()
    #expect(state.selection == ["d"])
    state.select(nil)
    try state.setNarrowing(.init(formats: [.PDF]))
    var list = state.list
    list.hideFinished = true
    try state.update(list: list, books: state.books)
    #expect(state.shown.isEmpty)
    await pane.load(request)
    #expect(pane.page.front?.item.id == "d")
    #expect(pane.page.books.last?.item.id == "a")
    pane.page.pile.show(0)
    var next = request.books
    next[1].progress = finished()
    await pane.load(.init(name: request.name, books: next, library: request.library))
    #expect(pane.page.front?.item.id == "c")
    await pane.load(.init(name: request.name, books: next.reversed(), library: request.library))
    #expect(pane.page.front?.item.id == "e")
  }

  @Test func visibleRanksAndTheSmallReturnAfterATurn() async throws {
    let state = try page()
    let pane = state.pane
    let page = pane.page
    page.measure(size: CGSize(width: 380, height: 796), statusBar: 24, fontScale: 1)
    await pane.load(.init(name: textKey(state.list.name), books: state.books, library: .init()))
    let places = ListPagePlaces()
    places.pane = ListPanePlaces(pane: pane, origin: CGPoint(x: 92, y: 24), sheetWidth: 708)
    let source = try #require(ListFlightTests().place())
    let bounds = CGRect(x: 0, y: 0, width: 1180, height: 820)
    func plan() throws -> ListFlightPlan {
      try #require(places.plan(key: ListFlightTests().key, from: source, inside: bounds,
                               items: state.coverItems.map(\.id), visible: { _ in false }))
    }
    let opening = try plan()
    #expect(opening.name == nil && opening.sheetTravel == 708)
    #expect(opening.covers.map(\.itemID) == ["b", "a", "c"])
    let front = try #require(opening.covers.first)
    #expect(front.index == 1 && front.to.midX == 282)
    #expect(front.to.minY == 24 + LibraryFoldMetrics.coverTop)
    #expect(front.to.size == page.metrics.cover)
    for side in opening.covers.dropFirst() {
      #expect(abs(side.to.width / front.to.width - 0.8) < 0.001)
      #expect(abs(abs(side.to.midX - front.to.midX) / front.to.width - 0.6) < 0.001)
      #expect(abs(side.shade - 0.3) < 0.001)
    }
    page.pile.show(1)
    let returned = try single(plan().covers)
    #expect(returned.index == 2 && returned.itemID == "c")
    page.pile.show(3)
    pane.hidden = true
    page.measure(size: CGSize(width: 1088, height: 796), statusBar: 24, fontScale: 1)
    page.fold.move(to: page.fold.range)
    let small = try single(plan().covers)
    #expect(small.index == 0 && small.item?.id == "e")
    #expect(abs(small.to.minX - 112) < 0.01 && abs(small.to.minY - 26) < 0.01)
    #expect(abs(small.to.width - 34) < 0.01 && abs(small.to.height - 51) < 0.01)
  }
}
