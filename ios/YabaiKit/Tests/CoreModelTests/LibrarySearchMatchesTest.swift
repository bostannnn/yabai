import Foundation
import Testing

@testable import CoreModel

struct LibrarySearchMatchesTest {

  private let lustCaution = ReadableItem(
    id: "1", sourceType: .GRIMMORY, libraryId: "1", title: "Lust, Caution", format: .EPUB,
    description:
      "In Japanese-occupied Shanghai during World War II, Wong Chia-chi poses as a society wife to seduce Mr. Yee, a collaborator, so that he can be assassinated. Julia Lovell's translation.",
    bookMetadata: BookMetadata(
      author: "Eileen Chang", genres: ["Historical Fiction"], tags: ["Espionage", "China"]))

  @Test("a description match gives its sentence with the words marked")
  func case1() throws {
    let snippet = try #require(librarySearchSnippet(lustCaution, "shanghai"))
    #expect(snippet.source == .DESCRIPTION)
    #expect(
      snippet.text
        == "In Japanese-occupied Shanghai during World War II, Wong Chia-chi poses as a society wife to seduce Mr. Yee, a collaborator, so that he can be assassinated."
    )
    #expect(snippet.matches.count == 1)
    let mark = try #require(snippet.matches.first)
    #expect(
      (snippet.text as NSString).substring(
        with: NSRange(location: mark.lowerBound, length: mark.count)) == "Shanghai")
  }
  @Test("a tag or genre match names it, and a title match needs no reason")
  func case2() throws {
    #expect(
      librarySearchSnippet(lustCaution, "espion")
        == LibrarySearchSnippet(text: "Espionage", matches: [0..<6], source: .TAG))
    #expect(librarySearchSnippet(lustCaution, "historical")?.source == .GENRE)
    for query in ["caution", "eileen", "dragons"] {
      #expect(librarySearchSnippet(lustCaution, query) == nil)
    }
  }
  @Test("tag suggestions put whole names first and count books")
  func case3() throws {
    let items = [
      lustCaution,
      lustCaution.copy {
        $0.id = "2"
        $0.bookMetadata = BookMetadata(tags: ["Japan", "Japanese art"])
      },
      lustCaution.copy {
        $0.id = "3"
        $0.bookMetadata = BookMetadata(tags: ["Japan"])
      },
    ]
    let sorting = LibraryTagSorting().with([
      LibraryTagSortChange(
        field: .TAG, name: "Japan", choice: LibraryTagChoice(kind: .PLACE, region: .ASIA))
    ])
    #expect(
      try librarySearchTagSuggestions(items, "japan", sorting) == [
        LibrarySearchTagSuggestion(chip: LibraryBrowseChip(row: .SET_IN, value: "Japan"), count: 2),
        LibrarySearchTagSuggestion(
          chip: LibraryBrowseChip(row: .ABOUT, value: "Japanese art"), count: 1),
      ])
    #expect(try librarySearchTagSuggestions(items, "j", sorting).isEmpty)
    #expect(try librarySearchTagSuggestions(items, "japan", sorting, panels: [.Tag]).map { $0.chip.row } == [.ABOUT])
    #expect(try librarySearchTagSuggestions(items, "japan", sorting, panels: []).isEmpty)
  }

  @Test("a scan the reader has typed past stops")
  func cancelledScanStops() async {
    let items = [lustCaution]
    let scan = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try librarySearchTagSuggestions(items, "japan", LibraryTagSorting())
    }
    await #expect(throws: CancellationError.self) { try await scan.value }
  }
}
