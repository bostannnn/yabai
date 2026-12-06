import Foundation
import Testing

@testable import CoreModel

struct LibraryFilterTagSectionsTest {

  private var sorting: LibraryTagSorting {
    LibraryTagSorting().with([
      tag("China", .PLACE, .ASIA), tag("England", .PLACE, .EUROPE), tag("London", .PLACE, .EUROPE),
      tag("Berlin", .PLACE, .EUROPE),
      tag("World War II", .ERA), tag("19th century", .ERA), tag("1850s", .ERA), tag("1930s", .ERA),
    ])
  }
  private var items: [ReadableItem] {
    [
      book("1", ["London", "19th century", "Espionage"], ["Dark"]),
      book("2", ["England", "London", "1850s"], ["Funny"]),
      book("3", ["Berlin", "1930s", "World War II", "Espionage"], ["Dark", "Tense"]),
      book("4", ["China", "World War II", "Espionage"], ["Dark"]),
    ]
  }
  private func tag(_ name: String, _ kind: LibraryTagKind, _ region: LibraryPlaceRegion? = nil)
    -> LibraryTagSortChange
  {
    LibraryTagSortChange(
      field: .TAG, name: name, choice: LibraryTagChoice(kind: kind, region: region))
  }
  private func book(_ id: String, _ tags: [String], _ moods: [String] = []) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .GRIMMORY, libraryId: "1", title: "Book \(id)", format: .EPUB,
      bookMetadata: BookMetadata(tags: tags, moods: moods))
  }

  @Test("the app guesses places, eras and nothing else")
  func case1() throws {
    #expect(libraryTagGuess("Japan") == LibraryTagChoice(kind: .PLACE, region: .ASIA))
    #expect(
      libraryTagGuess("saint petersburg")
        == LibraryTagChoice(kind: .PLACE, region: .RUSSIA_AND_AROUND))
    #expect(libraryTagGuess("1930s") == LibraryTagChoice(kind: .ERA))
    #expect(libraryTagGuess("World War II") == LibraryTagChoice(kind: .ERA))
    #expect(libraryTagGuess("Espionage") == nil)
    #expect(libraryTagGuess("Kosovo") == nil)
    #expect(libraryPlaceRegionGuess("Tokyo") == .ASIA)
  }
  @Test("eras fall into piles in time order, and a pile's label names it back")
  func case2() throws {
    #expect(libraryEraSlot("19th century")?.label == "1800s")
    #expect(libraryEraSlot("14th century")?.label == "Middle Ages")
    #expect(libraryEraSlot("20th century") == nil)
    #expect(libraryEraSlot("World War II") == nil)
    for label in [
      "1800s", "1930s", "Ancient", "Middle Ages", "Prehistory", "Renaissance", "21st c.", "Future",
    ] { #expect(libraryEraPile(label)?.label == label) }
    #expect(libraryEraPile("World War II") == nil)
  }
  @Test("a tag nobody sorted counts under About, however much it looks like a place")
  func case3() throws {
    let facets = buildLibraryTagFilterFacets(
      items: items, filters: LibraryFilterState(), tagKindOf: LibraryTagSorting().kindOf)
    #expect(facets.places.isEmpty)
    #expect(facets.times.isEmpty)
    #expect(facets.tags.contains("China"))
    #expect(facets.counts.tags["espionage"] == 3)
  }
  @Test("cities fold into their country, and a book counts once in it")
  func case4() throws {
    let facets = buildLibraryTagFilterFacets(
      items: items, filters: LibraryFilterState(), tagKindOf: sorting.kindOf)
    #expect(facets.counts.places["england"] == 2)
    #expect(facets.counts.places["london"] == 2)
    #expect(facets.counts.places["germany"] == 1)
    #expect(facets.tags == ["Espionage"])
  }
  @Test("a picked country takes its cities' books, and a pile every era in it")
  func case5() throws {
    #expect(
      applyLibraryFilters(items: items, filters: LibraryFilterState(places: ["England"])).map(\.id)
        == ["1", "2"])
    #expect(
      applyLibraryFilters(items: items, filters: LibraryFilterState(places: ["Germany"])).map(\.id)
        == ["3"])
    #expect(
      applyLibraryFilters(items: items, filters: LibraryFilterState(times: ["1800s"])).map(\.id)
        == ["1", "2"])
    #expect(
      applyLibraryFilters(items: items, filters: LibraryFilterState(times: ["World War II"])).map(
        \.id) == ["3", "4"])
  }
  @Test(
    "two picks in a section mean either, sections narrow, and each counts what the others leave")
  func case6() throws {
    let narrowed = LibraryFilterState(places: ["China", "Germany"], moods: ["Tense"])
    let facets = buildLibraryTagFilterFacets(
      items: items, filters: narrowed, tagKindOf: sorting.kindOf)
    #expect(
      applyLibraryFilters(items: items, filters: LibraryFilterState(places: ["China", "Germany"]))
        .map(\.id) == ["3", "4"])
    #expect(applyLibraryFilters(items: items, filters: narrowed).map(\.id) == ["3"])
    #expect(facets.counts.places["germany"] == 1)
    #expect(facets.counts.places["china"] == nil)
    #expect(facets.counts.moods["dark"] == 2)
    #expect(facets.times.sorted() == ["1930s", "World War II"])
  }
  @Test("a Kavita Location is a place at once")
  func case7() throws {
    let comic = book("5", ["Noir"]).copy {
      $0.comicMetadata = ComicMetadata(locations: ["Gotham City"])
    }
    #expect(comic.libraryBrowseValues(.SET_IN, LibraryTagSorting()) == ["Gotham City"])
    #expect(
      applyLibraryFilters(items: [comic], filters: LibraryFilterState(places: ["Gotham City"])).map(
        \.id) == ["5"])
  }
  @Test("a tag on the book page narrows its section to it and keeps the others")
  func case8() throws {
    let state = LibraryFilterState(places: ["China"], moods: ["Dark"])
    #expect(
      state.filteringBy(LibraryBrowseChip(row: .SET_IN, value: "England"))
        == LibraryFilterState(places: ["England"], moods: ["Dark"]))
    #expect(state.filteringBy(LibraryBrowseChip(row: .WHEN, value: "1800s")).times == ["1800s"])
    #expect(LibraryBrowseChip(row: .ABOUT, value: "Espionage").filterPanel == .Tag)
    #expect(LibraryBrowseChip(row: .SHELF, value: "Spy Fiction").filterPanel == nil)
  }
  @Test("Save as list keeps places and times as tag rules of their own")
  func case9() throws {
    let rules = LibraryFilterState(places: ["England"], times: ["1800s"], moods: ["Dark"])
      .toListRules(
        .GRIMMORY, placeTags: { libraryPlaceTags($0, items) },
        timeTags: { libraryTimeTags($0, items) }
      ).rules
    #expect(rules.contains(ListRule(field: .Tag, operator: .AnyOf, values: ["England", "London"])))
    #expect(
      rules.contains(
        ListRule(field: .Tag, operator: .AnyOf, values: ["1800s", "1850s", "19th century"])))
    #expect(rules.contains(ListRule(field: .Mood, operator: .AnyOf, values: ["Dark"])))
  }
}
