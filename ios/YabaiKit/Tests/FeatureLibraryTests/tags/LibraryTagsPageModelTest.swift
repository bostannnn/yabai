import CoreModel
import Testing

@testable import FeatureLibrary

struct LibraryTagsPageModelTest {
  @Test("a few new tags are rows, many are grouped by the guess") func guessGroups() {
    let few = libraryTagsPageModel(
      items: [book("1", ["Japan", "Espionage"])], source: .GRIMMORY, sorting: LibraryTagSorting())
    let many = libraryTagsPageModel(
      items: [book("1", (1...11).map { "Tag \($0)" })], source: .GRIMMORY,
      sorting: LibraryTagSorting())
    #expect(!few.reviewsGuesses)
    #expect(few.new.count == 2)
    #expect(many.reviewsGuesses)
  }
  @Test("only the source's own books count") func ownSource() {
    let model = libraryTagsPageModel(
      items: [book("1", ["Japan"]), book("2", ["Russia"]).copy { $0.sourceType = .KAVITA }],
      source: .GRIMMORY, sorting: LibraryTagSorting())
    #expect(model.entries.map(\.name) == ["Japan"])
  }
  @Test("places group in the regions' order and times by the timeline, then periods")
  func grouping() {
    let entries = libraryTagsPageModel(
      items: [
        book("1", ["Paris", "Japan", "United States", "1930s", "World War II", "Prehistory"])
      ], source: .GRIMMORY, sorting: LibraryTagSorting()
    ).entries
    let regions = libraryTagsByRegion(entries: entries) { $0.proposed }.map(\.0)
    let (timeline, periods) = libraryTagsByTime(
      entries: entries.filter { $0.proposed.kind == .ERA })
    #expect(regions == [.AMERICAS, .EUROPE, .ASIA])
    #expect(timeline.map(\.name) == ["Prehistory", "1930s"])
    #expect(periods.map(\.name) == ["World War II"])
  }
  @Test("a new row says the guess and offers one thing to do") func row() throws {
    let entries = libraryTagsPageModel(
      items: [
        book("1", ["Iceland", "Kosovo", "1930s"]).copy {
          $0.sourceType = .KAVITA
          $0.comicMetadata = ComicMetadata(locations: ["Gotham City", "Tokyo"])
        }
      ], source: .KAVITA, sorting: LibraryTagSorting()
    ).entries
    func entry(_ name: String) throws -> LibraryTagEntry {
      try #require(entries.first { $0.name == name })
    }
    #expect(
      try libraryTagNewRowLine(entry: entry("Iceland")) == "1 book · Looks like a place · Europe")
    #expect(try libraryTagNewRowAction(entry: entry("Iceland")) == "Accept")
    #expect(
      try libraryTagNewRowLine(entry: entry("Kosovo")) == "1 book · No guess, in About for now")
    #expect(try libraryTagNewRowAction(entry: entry("Kosovo")) == "Keep in About")
    #expect(try libraryTagNewRowLine(entry: entry("1930s")) == "1 book · Looks like a time")
    #expect(
      try libraryTagNewRowLine(entry: entry("Tokyo")) == "Location · 1 book · Looks like Asia")
    #expect(
      try libraryTagNewRowLine(entry: entry("Gotham City")) == "Location · 1 book · No region guess"
    )
    #expect(try libraryTagNewRowAction(entry: entry("Gotham City")) == "Pick a region")
  }
  @Test("the hub row says what waits") func summary() {
    let items = [
      book("1", ["Japan", "Espionage"]), book("2", ["Russia"]).copy { $0.sourceType = .KAVITA },
    ]
    #expect(libraryTagsSummary(items: items, sortingBySource: [:]) == "3 tags to check")
    let sorted: ModelOrderedMap<SourceType, LibraryTagSorting> = [
      .GRIMMORY: LibraryTagSorting().with([
        LibraryTagSortChange(
          field: .TAG, name: "Japan", choice: LibraryTagChoice(kind: .PLACE, region: .ASIA)),
        LibraryTagSortChange(
          field: .TAG, name: "Espionage", choice: LibraryTagChoice(kind: .THEME)),
      ])
    ]
    #expect(libraryTagsSummary(items: items, sortingBySource: sorted) == "1 new tag")
    #expect(
      libraryTagsSummary(items: Array(items.prefix(1)), sortingBySource: sorted)
        == "Where Filters shows each tag")
  }
  private func book(_ id: String, _ tags: [String]) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .GRIMMORY, libraryId: "1", title: "Book \(id)", format: .EPUB,
      bookMetadata: BookMetadata(tags: tags))
  }
}
