import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLists

struct HomeReadingOrderTest {
  var all: ModelStringMap<ReadableItem> {
    ModelStringMap(
      ["a", "b", "c", "d", "other"].map {
        ($0, book($0, source: $0 == "c" ? .GRIMMORY : .KAVITA))
      })
  }
  var order: UserList {
    testList(
      "list:order", name: "The Long Eclipse",
      entries: ["a", "b", "c", "d"].enumerated().map {
        book($0.element, source: $0.element == "c" ? .GRIMMORY : .KAVITA)
          .toUserListEntry(position: $0.offset, addedAtEpochMillis: 1)
      }, opened: 10)
  }
  @Test("the card follows the order when the book read last was finished and is in it")
  func follows() {
    let home = homeReadingOrder([order], all, ["a": finished(50)], .KAVITA)
    #expect(home?.underWay.next.item?.id == "b")
    #expect(home?.overline == "Next in The Long Eclipse · 2 of 4")
    #expect(home?.thenLine == "Then Book c, Book d")
  }
  @Test("it doesn't when something else was read since, or the next book is another library's")
  func another() {
    #expect(
      homeReadingOrder([order], all, ["a": finished(50), "other": started(60)], .KAVITA) == nil)
    #expect(homeReadingOrder([order], all, ["a": finished(50), "b": finished(55)], .KAVITA) == nil)
    #expect(
      homeReadingOrder([order], all, ["a": finished(50), "b": finished(55)], .GRIMMORY)?.underWay
        .next.item?.id == "c")
  }
  private func book(_ id: String, source: SourceType) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: source, libraryId: "lib", title: "Book \(id)", format: .EPUB,
      kind: .BOOK)
  }
}
