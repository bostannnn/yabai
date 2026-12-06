import Foundation
import Testing

@testable import CoreModel

struct LibraryFilterFacetCountsTest {

  private var items: [ReadableItem] {
    [
      book("e1", .EPUB, ["Ruth Amari", "ruth amari"]), book("e2", .EPUB, ["Lena Aster"]),
      book("p1", .PDF, ["Ruth Amari"]),
    ]
  }
  private func book(_ id: String, _ format: FormatType, _ authors: [String]) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .LOCAL, libraryId: "local", isLocalImport: true, title: id,
      format: format,
      bookMetadata: BookMetadata(author: authors.first, authors: Array(authors.dropFirst())))
  }
  private func countsFor(_ filters: LibraryFilterState) -> LibraryFilterFacetCounts {
    buildContextualLibraryFilterFacets(
      items: items, filters: filters,
      readingStatusProvider: { ["e1": .IN_PROGRESS, "e2": .FINISHED, "p1": .IN_PROGRESS][$0.id] }
    ).counts
  }

  @Test("unfiltered counts every value once per item")
  func case1() throws {
    let counts = countsFor(LibraryFilterState())
    #expect(counts.formats == [.EPUB: 2, .PDF: 1])
    #expect(counts.readingStatuses == [.NOT_STARTED: 0, .IN_PROGRESS: 2, .FINISHED: 1])
    #expect(counts.countOf(.Author, "Ruth Amari") == 2)
    #expect(counts.countOf(.Author, "RUTH AMARI") == 2)
    #expect(counts.countOf(.Author, "Lena Aster") == 1)
    #expect(counts.countOf(.Author, "Nobody") == 0)
  }
  @Test("a dimension is counted under the other filters but not its own")
  func case2() throws {
    let counts = countsFor(LibraryFilterState(formats: [.EPUB], readingStatuses: [.IN_PROGRESS]))
    #expect(counts.formats == [.EPUB: 1, .PDF: 1])
    #expect(counts.readingStatuses[.IN_PROGRESS] == 1)
    #expect(counts.readingStatuses[.FINISHED] == 1)
    #expect(counts.countOf(.Author, "Ruth Amari") == 1)
    #expect(counts.countOf(.Author, "Lena Aster") == 0)
  }
  @Test("a format the other filters rule out stays in the counts at zero")
  func case3() throws {
    #expect(
      countsFor(LibraryFilterState(readingStatuses: [.FINISHED])).formats == [.EPUB: 1, .PDF: 0])
  }
  @Test("the facet values are unchanged by counting")
  func case4() throws {
    let facets = buildContextualLibraryFilterFacets(items: items, filters: LibraryFilterState())
    #expect(facets.authors == ["Ruth Amari", "Lena Aster"])
    #expect(facets.formats == [.PDF, .EPUB])
  }
}
