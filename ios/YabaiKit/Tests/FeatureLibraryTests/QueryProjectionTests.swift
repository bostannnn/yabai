import CoreModel
import Testing
@testable import FeatureLibrary

struct QueryProjectionTests {
  @Test func queryReusesRowsButInvalidatesOnMeaningfulInputs() throws {
    let computer = LibraryDerivedStateComputer()
    let book = ReadableItem(
      id: "local:1", sourceType: .LOCAL, libraryId: "books", title: "House", format: .PDF,
      pageCount: 20, bookMetadata: .init(author: "Kate Snow"))
    var input = LibraryDerivedStateInput(
      selectedSource: .LOCAL, libraries: [], items: [
        book.copy { $0.id = "local:2"; $0.title = "Lake House" }, book,
        book.copy { $0.id = "local:3"; $0.title = "Firehouse" },
      ])
    func compare(_ query: String) throws {
      input.selectedLibrarySearchQuery = query
      let fresh = LibraryDerivedStateComputer()
      let quick = try computer.computeQuick(input)
      #expect(try quick == fresh.computeQuick(input))
      #expect(try computer.compute(input) == fresh.compute(input))
      if !input.pagedGridActive {
        let expected = buildVisibleLibraryItems(
          sourceItems: quick.sourceItems, filterState: input.selectedLibraryFilters,
          searchQuery: query, sortMode: input.selectedLibrarySortMode,
          downloadedRemoteItemIds: input.locallyAvailableRemoteItemIds,
          pageCountByItemId: quick.pageCountByItemId, preserveInputOrder: input.orderedItemScope != nil)
        #expect(quick.visibleItems == expected)
      }
    }
    input.pagedGridActive = true
    try compare("")
    input.pagedGridActive = false
    for query in ["hous", "house", "lake ho", "kate", "  ", "zzz"] { try compare(query) }
    input.items[1].title = "River"
    input.items[1].pageCount = 90
    input.progressByItemId[book.id] = .init(label: "Done", fraction: 1, lastReadAtEpochMillis: 0, isFinished: true)
    input.ratingByItemId[book.id] = 4
    try compare("house")
    input.selectedLibraryFilters.libraries = ["missing"]
    try compare("house")
    input.selectedLibraryFilters = .init()
    input.orderedItemScope = .init(key: "picked", itemIds: ["local:3", "local:2"])
    try compare("house")
    try compare("")
  }
}
