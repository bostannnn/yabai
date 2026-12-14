import CoreModel
import Testing
@testable import FeatureLibrary

struct CatalogReuseTests {
  @Test func rebuiltCatalogHitsButSameCountAndIDsDoNotMaskChanges() throws {
    let computer = LibraryDerivedStateComputer()
    let book = ReadableItem(
      id: "local:1", sourceType: .LOCAL, libraryId: "local", title: "First", format: .EPUB)
    var input = LibraryDerivedStateInput(
      selectedSource: .LOCAL,
      libraries: [Library(id: "local", sourceType: .LOCAL, title: "Books")], items: [book])
    _ = try computer.compute(input)
    input.items = input.items.map { $0 }
    input.libraries = input.libraries.map { $0 }
    _ = try computer.compute(input)
    #expect(computer.derivedStateCacheHits == 1)
    input.items[0].title = "Second"
    #expect(try computer.computeQuick(input).visibleItems.first?.title == "Second")
    #expect(try computer.compute(input).visibleItems.first?.title == "Second")
    input.libraries[0].title = "Renamed"
    #expect(try computer.compute(input).selectedSourceLibraryTitlesById["local"] == "Renamed")
    #expect(computer.derivedStateCacheHits == 1)
  }
}
