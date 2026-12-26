import CoreModel
import FeatureLibrary
import Testing
@testable import FeatureLists

struct FinishedBooksTest {
  private func book(_ id: String, _ source: SourceType) -> ReadableItem {
    .init(id: id, sourceType: source, libraryId: "1", title: id, format: .EPUB)
  }
  private func issue(_ id: String, _ series: String, _ key: String) -> ReadableItem {
    .init(id: id, sourceType: .KAVITA, libraryId: "1", remoteFileType: key, title: id,
          format: .CBZ, comicMetadata: .init(series: series))
  }
  private func read(_ at: Int64) -> ItemProgressSummary {
    .init(label: "Finished", fraction: 1, lastReadAtEpochMillis: at, isFinished: true)
  }

  @Test func allSourcesLastReadFirstThenUndated() throws {
    let items = [book("local", .LOCAL), book("grimmory", .GRIMMORY), book("undated", .GRIMMORY),
                 book("last screen", .LOCAL), book("reading", .LOCAL), book("new", .LOCAL)]
    let progress: ModelStringMap<ItemProgressSummary> = [
      "local": read(10), "grimmory": read(30), "undated": read(0),
      "last screen": .init(label: "", fraction: 0.9995, lastReadAtEpochMillis: 20),
      "reading": .init(label: "", fraction: 0.5, lastReadAtEpochMillis: 40)]
    let list = try finishedBooks(items, progress, nowEpochMillis: 100).list
    #expect(list.sortedEntries().map(\.itemId) == ["grimmory", "last screen", "local", "undated"])
    #expect(list.tileCaption(progress) == "Updates itself · 4")
    #expect(!list.isEditable && list.isBuiltFromRules)
    let books = list.books(ModelStringMap(items.map { ($0.id, $0) }), progress)
    #expect(books.allSatisfy { $0.isFinished })
    #expect(books.nextToRead() == nil)
    #expect(books.finishedSummaryLine() == "4 books")
  }

  private var saga: [ReadableItem] { (1...3).map { issue("saga-\($0)", "Saga", "7") } }
  private let id = "kavita:series:1::7"

  @Test func seriesIsOneEntryOnceAllIssuesAreRead() throws {
    let bone = (1...2).map { issue("bone-\($0)", "Bone", "8") }
    let items = saga + bone + [book("novel", .KAVITA)]
    let progress: ModelStringMap<ItemProgressSummary> = [
      "saga-1": read(10), "saga-2": read(50), "saga-3": read(30), "bone-1": read(60), "novel": read(40)]
    let done = try finishedBooks(items, progress, nowEpochMillis: 100)
    #expect(done.list.sortedEntries().map(\.itemId) == [id, "novel"])
    #expect(done.seriesById[id]?.title == "Saga")
    var lookup = ModelStringMap(items.map { ($0.id, $0) })
    lookup[id] = done.seriesById[id]
    let books = done.list.books(lookup, progress)
    #expect(books.allSatisfy { $0.isFinished })
    #expect(books.nextToRead() == nil)
    #expect(books.finishedSummaryLine() == "1 book · 1 series")
    #expect(Array(books.prefix(1)).finishedSummaryLine() == "1 series")
  }

  @MainActor @Test func starsIncludeOnlyRatedIssuesAndRefreshOnTheOpenPage() throws {
    let items = saga + [book("novel", .LOCAL)]
    let progress = ModelStringMap(items.map { ($0.id, read(1)) })
    let done = try finishedBooks(items, progress, nowEpochMillis: 100)
    let stars = done.ratings(["saga-1": 10, "saga-2": 7, "novel": 8])
    #expect(stars["novel"]?.mark == "4 ★")
    #expect(stars[id]?.mark == "Avg 4.3 ★")
    #expect(done.ratings([:]).isEmpty)
    var lookup = done.seriesById
    lookup["novel"] = items.last
    let books = done.list.books(lookup, progress)
    let page = try UserListPageState(list: done.list, books: books, ratingByItemId: stars,
      onOpenBook: { _ in }, onEdit: {}, onFilters: { _ in })
    #expect(page.caption == "Updates itself · every source")
    #expect(page.summary == "1 book · 1 series")
    #expect(page.shown.first?.line.hasPrefix("4 ★ · ") == true)
    #expect(page.shown.last?.line == "Avg 4.3 ★ · 3 issues")
    try page.update(list: done.list, books: books, ratingByItemId: done.ratings(["novel": 9]))
    #expect(page.shown.first?.line.hasPrefix("4.5 ★ · ") == true)
    #expect(page.shown.last?.line == "3 issues")
  }
}
