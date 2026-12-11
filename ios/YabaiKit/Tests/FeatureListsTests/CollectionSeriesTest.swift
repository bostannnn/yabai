import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLists

struct CollectionSeriesTest {
  func kavita(_ chapter: String, _ id: String, _ series: String, _ format: FormatType)
    -> ReadableItem
  {
    ReadableItem(
      id: "kavita:item:\(chapter)", sourceType: .KAVITA, libraryId: "kavita:library:1",
      remoteId: chapter, remoteFileType: id, title: series, format: format,
      comicMetadata: ComicMetadata(series: series))
  }
  func series(_ id: String) -> String { "kavita:series:kavita:library:1::\(id)" }
  var issue1: ReadableItem { kavita("1", "100", "Saga", .CBZ) }
  var novel: ReadableItem { kavita("3", "200", "Dune", .EPUB) }
  var all: [ReadableItem] { [issue1, kavita("2", "100", "Saga", .CBZ), novel] }
  var collection: ServerShelf {
    ServerShelf(
      id: "kavita:collection:2", sourceType: .KAVITA,
      remote: RemoteShelf(remoteId: "2", name: "Eisner winners"), order: .Title,
      hideFinished: false, itemIds: [series("100"), series("200"), series("999")],
      kind: .ServerCollection)
  }
  @Test(
    "a collection's series are found as the library shows them, and one the library doesn't hold stays out"
  ) func lookup() throws {
    let byId = try listItemsById(all, [collection])
    let comic = try #require(byId[series("100")])
    #expect(comic.sourceType == .KAVITA && comic.isSeriesContainer())
    #expect(comic.title == "Saga")
    #expect(comic.issueCount == 2)
    #expect(byId[series("200")] == novel)
    #expect(byId[series("999")] == nil)
    #expect(byId[issue1.id] == issue1)
  }
  @Test("a collection as a list keeps its series ids, so taking one off names the series")
  func ids() throws {
    let byId = try listItemsById(all, [collection])
    let list = try collection.toUserList(byId)
    #expect(list.entries.map(\.itemId) == [series("100"), series("200")])
    #expect(list.tileCaption([:]) == "Collection · 2 series")
    let books = list.books(
      byId, [novel.id: ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)])
    #expect(books.map { $0.item?.title } == ["Dune", "Saga"])
    #expect(books.first { $0.item == novel }?.isFinished == true)
  }
  @Test("without a collection the lookup is the catalog by id") func without() throws {
    let shelf = collection.copy {
      $0.kind = .ServerReadingList
      $0.itemIds = [series("100")]
    }
    #expect(try listItemsById(all, [shelf]) == ModelStringMap(all.map { ($0.id, $0) }))
  }
}
