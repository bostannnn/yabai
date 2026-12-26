import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLists

struct UserListBooksTest {
  @Test("books follow the list's order and a book that left the library stays, missing")
  func order() {
    let list = testList(entries: [
      entry("a", 1, added: 3), entry("gone", 0), entry("b", 2, added: 2),
    ])
    let books = list.books(items("a", "b"), [:])
    #expect(books.map { $0.entry.itemId } == ["gone", "a", "b"])
    #expect(books.first?.isMissing == true)
    #expect(
      list.copy { $0.order = .DateAdded }.sortedEntries().map(\.itemId) == ["a", "b", "gone"])
  }
  @Test("next to read skips finished and missing books") func next() {
    let list = testList(entries: [
      entry("done", 0), entry("gone", 1), entry("next", 2), entry("later", 3),
    ])
    #expect(
      list.books(items("done", "next", "later"), ["done": finished()]).nextToRead()?.entry.itemId
        == "next")
  }
  @Test("stalled holds started books left for three weeks, newest first, and nothing finished or only opened")
  func stalled() {
    let day: Int64 = 24 * 60 * 60 * 1000
    let now: Int64 = 100 * 24 * 60 * 60 * 1000
    let all = ["old", "recent", "older", "done", "unstarted", "opened", "last screen"].map { listBook($0) }
    let progress: ModelStringMap<ItemProgressSummary> = [
      "old": started(now - 30 * day), "older": started(now - 60 * day),
      "recent": started(now - 2 * day), "done": finished(now - 40 * day),
      "opened": .init(label: "", fraction: 0.004, lastReadAtEpochMillis: now - 40 * day),
      "last screen": .init(label: "", fraction: 0.9995, lastReadAtEpochMillis: now - 40 * day),
      "unstarted": ItemProgressSummary(
        label: "", fraction: 0, lastReadAtEpochMillis: now - 40 * day),
    ]
    let list = stalledList(all, progress, nowEpochMillis: now)
    #expect(list.sortedEntries().map(\.itemId) == ["old", "older"])
    #expect(list.tileCaption(progress) == "Updates itself · 2")
  }
  @Test("the reading order under way is the most recently opened one with a book left")
  func underway() {
    let done = testList("list:done", entries: [entry("a", 0)], opened: 9)
    let on = testList("list:on", entries: [entry("a", 0), entry("b", 1), entry("c", 2)], opened: 5)
    let collection = testList("list:c", entries: [entry("c", 0)], opened: 10).copy {
      $0.order = .Title
    }
    let result = readingOrderUnderWay(
      [done, on, collection], items("a", "b", "c"), ["a": finished()])
    #expect(result?.list.id == "list:on")
    #expect(result?.next.entry.itemId == "b")
    #expect(result?.position == 2)
    #expect(result?.count == 3)
  }
  @Test("no reading order is under way until a book is opened from one") func unopened() {
    #expect(readingOrderUnderWay([testList(entries: [entry("a", 0)])], items("a"), [:]) == nil)
  }
  @Test("tile captions say the order and how far you are") func captions() {
    let list = testList(entries: [entry("a", 0), entry("b", 1)])
    #expect(list.tileCaption([:]) == "2 books")
    #expect(list.tileCaption(["a": finished()]) == "1 of 2 read")
    #expect(
      list.copy {
        $0.order = .DateAdded
        $0.entries = Array($0.entries.prefix(1))
      }.tileCaption([:]) == "1 book")
  }
  @Test("the screen puts Want to read and Stalled first, then the lists you used last")
  func screen() throws {
    let finished = try finishedBooks([], [:], nowEpochMillis: 100).list
    let want = testList(UserListIds.WantToRead, kind: .WantToRead)
    let older = testList("list:older")
    let newer = testList("list:newer", opened: 50)
    let stalled = stalledList([], [:], nowEpochMillis: 100 * 24 * 60 * 60 * 1000)
    #expect(
      orderedForScreen([older, want, newer], stalled, finished).map(\.id) == [
        UserListIds.WantToRead, UserListIds.Stalled, "list:newer", "list:older", UserListIds.Finished,
      ])
  }
  @Test("a book page names the lists that hold the book, Want to read first, and never Stalled")
  func membership() {
    let order = testList("list:order", entries: [entry("x", 0), entry("a", 1), entry("y", 2)])
    let byTitle = testList("list:titles", entries: [entry("a", 0)]).copy { $0.order = .Title }
    let want = testList(
      UserListIds.WantToRead, name: "Want to read", kind: .WantToRead, entries: [entry("a", 0)])
    let stalled = testList(UserListIds.Stalled, kind: .Stalled, entries: [entry("a", 0)])
    let finished = testList(UserListIds.Finished, kind: .Finished, entries: [entry("a", 0)])
    let other = testList("list:other", entries: [entry("b", 0)])
    let memberships = bookListMemberships("a", [order, byTitle, stalled, finished, other, want])
    #expect(memberships.map(\.listId) == [UserListIds.WantToRead, "list:order", "list:titles"])
    #expect(memberships[1].line == "Number 2 of 3 · Read next follows this list")
    #expect(memberships[2].line == "Your list · 1 book")
  }
}
