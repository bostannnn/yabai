import CoreModel
import FeatureLibrary
import Foundation
import Synchronization
import Testing
import YabaiUI
@testable import FeatureLists

private func listIssue(_ number: Int, prefix: String = "i", series: String = "Ink") -> ReadableItem {
  ReadableItem(id: prefix + String(number), sourceType: .KAVITA, libraryId: "test",
               title: "\(series) \(number)", format: .CBZ,
               comicMetadata: .init(series: series, issueNumber: String(number)))
}

struct ListPagePileTest {
  private let done = ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)
  private let started = ItemProgressSummary(label: "25%", fraction: 0.25, currentPage: 18)

  private func book(_ n: Int, _ finished: Bool = false) -> UserListBook {
    let item = listBook(String(n), source: .LOCAL, format: .PDF)
    return UserListBook(entry: item.toUserListEntry(position: n, addedAtEpochMillis: 0),
                        item: item, progress: finished ? done : nil)
  }

  private func ids(_ books: [UserListBook]) -> [String] {
    listPagePile(name: "Winter", books: books).books.map { $0.item.id }
  }

  @Test func nextInTheMiddleWrapsAroundInListOrder() {
    #expect(ids([book(7, true), book(4, true), book(9), book(1, true), book(2)]) == ["9", "1", "2", "7", "4"])
  }

  @Test func untouchedAndFinishedListsBothStartAtTheBeginning() {
    for finished in [false, true] {
      #expect(ids([4, 1, 3].map { book($0, finished) }) == ["4", "1", "3"])
    }
  }

  @MainActor @Test func oneBookOnlyComesOnceAndThePageSaysTheNameOfTheList() throws {
    let books = [book(5)]
    let page = try ListsPageAndSheetsAddedTest().page(testList(name: "Winter", entries: books.map(\.entry)), books)
    let pile = listPagePile(name: page.list.name, books: page.books)
    #expect(page.list.name == "Winter")
    #expect(try single(pile.books).item.id == "5")
  }

  @Test func aLongListAsksForDetailsOnlyForTheTwelveCoversItKeeps() {
    let books = (0..<40).map { n in book(n).copy { $0.progress = n < 9 ? done : started } }
    let calls = Mutex(0)
    let facts = ListPileFacts(pages: ["9": 72], timeLeft: { _, _ in
      calls.withLock { $0 += 1 }
      return 3000
    })
    let pile = listPagePile(name: "Winter", books: books, library: facts)
    #expect(pile.books.map { $0.item.id } == (9..<(9 + libraryPileMost)).map(String.init))
    #expect(calls.withLock { $0 } == libraryPileMost)
    #expect(pile.books.first?.progress?.pageCount == 72)
    #expect(pile.books.first?.timeLeftMillis == 3000)
  }

  @Test func missingRowsKeepTheirGridSlotsButNeverGetOnThePile() {
    let missing = book(3).copy { $0.item = nil }
    #expect(ids([book(1, true), missing, book(4), missing]) == ["4", "1"])
    #expect(ids([missing]).isEmpty)
    #expect(ids([]).isEmpty)
  }

  @Test func onlyTheCatalogEstablishesTheSizeOfASeries() throws {
    let issues = (1...25).map { listIssue($0) }
    let item = try #require(issues.first { $0.id == "i12" })
    let books = [UserListBook(entry: item.toUserListEntry(position: 0, addedAtEpochMillis: 0),
                              item: item, progress: started)]
    #expect(try single(listPagePile(name: "Winter", books: books).books).entry.series == nil)
    let facts = ListPileFacts(items: issues.reversed(), progress: ["i1": done])
    let pile = listPagePile(name: "Winter", books: books, library: facts)
    let series = try #require(try single(pile.books).entry.series)
    #expect(series.count == 25 && series.index == 11 && series.read.first == 1)
  }

  @Test func justOpenedIsNotUnderWayInEitherTheHeaderOrTheRows() throws {
    var row = book(1)
    for saved in [ItemProgressSummary(label: "", fraction: 0.005),
                  ItemProgressSummary(label: "", fraction: 0.1, currentPage: 1, pageCount: 10)] {
      row.progress = saved
      #expect(row.resumeLabel == "Read next")
      #expect(try row.seriesRowLine() == "Series")
      #expect(try !row.rowLine(showSource: false).contains("%"))
      #expect(try !row.rowLine(showSource: false).contains("Page "))
    }
    row.progress = done
    #expect(!row.begun)
    #expect(try row.seriesRowLine() == "Finished")
  }
}

struct ListPageLayersTest {
  @Test func onlyANonemptyListInAWindowWithRoomHasAPane() {
    func pane(_ width: CGFloat, _ height: CGFloat, _ scale: Float, _ empty: Bool = false) -> CGFloat? {
      listPaneWidth(size: CGSize(width: width, height: height), scale: scale, empty: empty)
    }
    #expect(pane(1280, 800, 1) == 420)
    // The iOS Library gives large type a wider pane and reserves a full sheet beside it.
    #expect(pane(840, 600, 1.3) == nil)
    #expect(pane(839, 600, 1) == 320)
    #expect(pane(800, 1280, 1) == nil)
    #expect(pane(900, 900, 1) == nil)
    #expect(pane(1280, 800, 1.31) == 480)
    #expect(pane(1280, 800, 1, true) == nil)
    #expect(pane(1060, 800, 1.3) == 480)
    #expect(pane(852, 393, 1) == nil)
  }

  @Test func theHeaderStaysPutAndIsGoneThreeFifthsOfTheWayUp() {
    let midway = listHeaderPose(height: 300, room: 600, scroll: 90)
    #expect(midway == ListHeaderPose(remaining: 210, translation: 90, alpha: 0.5))
    #expect(listHeaderPose(height: 300, room: 600, scroll: 180).alpha == 0)
    #expect(listHeaderPose(height: 300, room: 600, scroll: 350).remaining == 0)
    #expect(listHeaderPose(height: 300, room: 600, scroll: -42) == .init(remaining: 342, translation: 0, alpha: 1))
  }

  @Test func tallHeaderScrollsTheExcessBeforeTheSheetCoversItsLastButton() {
    #expect(listHeaderPose(height: 1100, room: 600, scroll: 500) == .init(remaining: 600, translation: 0, alpha: 1))
    #expect(listHeaderPose(height: 1100, room: 600, scroll: 680) == .init(remaining: 420, translation: 180, alpha: 0.5))
    #expect(listHeaderPose(height: 1100, room: 600, scroll: 860).alpha == 0)
  }

  @Test func onlyMatchingVisibleCoversTravelAndATurnedOrHiddenPileReturnsJustItsFront() {
    func targets(_ front: String, _ turned: Bool, _ strip: Bool) -> [ListsPair<Int, String>] {
      paneTargets(folder: ["a", "b", "c"], visible: ["b", "c", "d"], front: front, turned: turned, strip: strip)
    }
    #expect(targets("b", false, false) == [.init(1, "b"), .init(2, "c")])
    #expect(targets("b", false, true) == [.init(1, "b")])
    #expect(targets("c", true, false) == [.init(2, "c")])
    #expect(targets("d", true, true) == [.init(0, "d")])
  }
}

private struct ListPageFixture: Decodable {
  struct Book: Decodable {
    let id: String, percent: Int, gone: Bool
    init(from decoder: Decoder) throws {
      var row = try decoder.unkeyedContainer()
      id = try row.decode(String.self)
      percent = try row.decode(Int.self)
      gone = try row.decode(Bool.self)
    }
  }
  struct Expected: Decodable, Equatable {
    let id: String, pages: Int?, count: Int?, index: Int?, begun: Bool
  }
  struct Pile: Decodable {
    let books: [Book], progress: [String: Int], next: String?, pile: [Expected]
  }
  struct Target: Decodable {
    let folder, visible: [String]
    let front: String, turned: Bool, strip: Bool
    let to: [Slot]
    struct Slot: Decodable {
      let pair: ListsPair<Int, String>
      init(from decoder: Decoder) throws {
        var row = try decoder.unkeyedContainer()
        pair = try ListsPair(row.decode(Int.self), row.decode(String.self))
      }
    }
  }
  let piles: [Pile], headers: [[CGFloat]], targets: [Target]
}

@Test func listPageKotlinFixtures() throws {
  let url = try #require(Bundle.module.url(forResource: "ListPage", withExtension: "json", subdirectory: "Fixtures"))
  let data = try JSONDecoder().decode(ListPageFixture.self, from: Data(contentsOf: url))
  let ink = (1...30).map { listIssue($0, prefix: "c") }
  let salt = (1...6).map { listIssue($0, prefix: "s", series: "Salt") }
  let pdf = (1...20).map { n in listBook("p\(n)", source: .LOCAL, format: .PDF).copy { $0.title = "Book \(n)" } }
  let catalog = Array((ink + salt + pdf).reversed())
  let lookup = ModelStringMap(catalog.map { ($0.id, $0) })
  func progress(_ percent: Int) -> ItemProgressSummary? {
    percent < 0 ? nil : .init(label: "\(percent)%", fraction: Float(percent) / 100, isFinished: percent == 100)
  }
  #expect(data.piles.count == 60 && data.headers.count == 204 && data.targets.count == 144)
  for sample in data.piles {
    let books = try sample.books.enumerated().map { index, row in
      let item = try #require(lookup[row.id])
      return UserListBook(entry: item.toUserListEntry(position: index, addedAtEpochMillis: 0),
                          item: row.gone ? nil : item, progress: progress(row.percent))
    }
    var facts = ListPileFacts(items: catalog, pages: ["p3": 72])
    for (id, percent) in sample.progress { facts.progress[id] = progress(percent) }
    #expect(books.nextToRead()?.item?.id == sample.next)
    let pile = listPagePile(name: "Winter", books: books, library: facts)
    let actual = pile.books.map { book in
      ListPageFixture.Expected(id: book.item.id, pages: book.pageCount, count: book.entry.series?.count,
                               index: book.entry.series?.index, begun: book.progress.readingStatus() == .IN_PROGRESS)
    }
    #expect(actual == sample.pile)
  }
  for row in data.headers {
    try #require(row.count == 6)
    let pose = listHeaderPose(height: row[0], room: row[1], scroll: row[2])
    #expect(pose.remaining == row[3] && pose.translation == row[4] && abs(pose.alpha - row[5]) < 0.00001)
  }
  for t in data.targets {
    #expect(paneTargets(folder: t.folder, visible: t.visible, front: t.front, turned: t.turned, strip: t.strip)
      == t.to.map(\.pair))
  }
}
