import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLists

struct ListDownloadsTest {
  var all: ModelStringMap<ReadableItem> {
    ModelStringMap(
      ["done", "local", "a", "b", "c", "d"].map {
        ($0, book($0, source: $0 == "local" ? .LOCAL : .GRIMMORY))
      })
  }
  let progress: ModelStringMap<ItemProgressSummary> = [
    "done": ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)
  ]
  func list(_ ids: String...) -> UserList {
    testList(entries: ids.enumerated().map { entry($0.element, $0.offset) })
  }
  @Test func anEmptyListKeepsTheSwitchOnlyWhileAutomaticDownloadsAreOn() {
    var empty = list()
    #expect(!empty.showsDownloadSwitch)
    empty.keepNextDownloaded = true
    #expect(empty.showsDownloadSwitch)
    empty.kind = .WantToRead
    #expect(empty.showsDownloadSwitch)
    var full = list("a")
    #expect(full.showsDownloadSwitch)
    full.kind = .ServerShelf
    #expect(!full.showsDownloadSwitch)
  }
  @Test("a list keeps its first three unread server books, in its order") func firstThree() throws {
    #expect(
      try list("done", "local", "gone", "a", "b", "c", "d").nextToKeepDownloaded(all, progress).map(
        \.id) == ["a", "b", "c"])
  }
  @Test("only lists that keep books ask, for what isn't here or asked for yet, each once")
  func queue() throws {
    let keeping = list("a", "b", "c").copy { $0.keepNextDownloaded = true }
    let also = list("b", "d").copy {
      $0.id = "list:other"
      $0.keepNextDownloaded = true
    }
    let quiet = list("d").copy { $0.id = "list:quiet" }
    let queue = try booksToKeepDownloaded(
      lists: [keeping, also, quiet], itemsById: all, progressByItemId: progress, onDevice: ["a"],
      asked: ["c"])
    #expect(queue.map(\.id) == ["b", "d"])
  }
  @Test("the line says what is ready and what is on its way") func line() {
    let next = ["a", "b", "c"].compactMap { all[$0] }
    #expect(
      keepDownloadedLine(next, ["a"], keeping: true)
        == "Book a is ready; Book b and Book c are on their way.")
    #expect(
      keepDownloadedLine(next, ["a", "b", "c"], keeping: true)
        == "Book a, Book b and Book c are ready.")
  }
  private func book(_ id: String, source: SourceType = .GRIMMORY) -> ReadableItem {
    ReadableItem(id: id, sourceType: source, libraryId: "g", title: "Book \(id)", format: .EPUB)
  }
  private func entry(_ id: String, _ position: Int) -> UserListEntry {
    UserListEntry(
      itemId: id, position: position, addedAtEpochMillis: 1, sourceType: .GRIMMORY,
      libraryId: "g", title: id, primaryText: nil, secondaryText: nil, coverUrl: nil,
      kind: .BOOK, format: .EPUB)
  }
}
