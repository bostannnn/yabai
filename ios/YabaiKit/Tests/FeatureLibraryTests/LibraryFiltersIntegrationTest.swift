import CoreModel
import Testing

@testable import FeatureLibrary

struct LibraryFiltersIntegrationTest {
  @Test("library filters use multi-valued metadata facets") func multipleFacets() {
    let item = ReadableItem(
      id: SourceType.GRIMMORY.remoteItemId("book-1"), sourceType: .GRIMMORY,
      libraryId: SourceType.GRIMMORY.remoteLibraryId("books"), remoteId: "book-1",
      title: "A Wizard of Earthsea", format: .EPUB, kind: .BOOK,
      bookMetadata: BookMetadata(
        author: "Ursula K. Le Guin", authors: ["Ursula K. Le Guin"], seriesName: "Earthsea",
        publishers: ["Parnassus"], genres: ["Fantasy"], tags: ["Wizard School"],
        languages: ["English"]))
    let filtered = applyLibraryFilters(
      items: [item],
      filters: LibraryFilterState(
        series: ["Earthsea"], publishers: ["Parnassus"], genres: ["Fantasy"],
        tags: ["Wizard School"], languages: ["English"]))
    let facets = buildLibraryFilterFacets(items: [item])
    #expect(filtered == [item])
    #expect(facets.publishers == ["Parnassus"])
    #expect(facets.genres == ["Fantasy"])
    #expect(facets.tags == ["Wizard School"])
    #expect(facets.languages == ["English"])
    #expect(facets.series == ["Earthsea"])
  }
  @Test("contextual facets respect active filters from other panels") func contextualFacets() {
    let comics = SourceType.KAVITA.remoteLibraryId("comics")
    let manga = SourceType.KAVITA.remoteLibraryId("manga")
    let office = comicItem(id: "raw-hero", libraryId: comics, title: "RaW Hero", tags: ["Office"])
    let sea = comicItem(id: "blue-period", libraryId: manga, title: "Blue Period", tags: ["Ocean"])
    let facets = buildContextualLibraryFilterFacets(
      items: [office, sea], filters: LibraryFilterState(libraries: [comics]))
    #expect(facets.libraries == [comics, manga])
    #expect(facets.tags == ["Office"])
  }
  @Test("library search ranks title phrase and prefix matches before weak metadata matches")
  func searchRanking() {
    let metadata = comicItem(
      id: "office", libraryId: "library", title: "Office Story", tags: ["raw her"])
    let prefix = comicItem(id: "raw-hero", libraryId: "library", title: "RaW Hero")
    let token = comicItem(id: "hero-raw", libraryId: "library", title: "Hero Raw")
    #expect(
      applyLibrarySearch(items: [metadata, token, prefix], query: "raw her").map(\.title) == [
        "RaW Hero", "Hero Raw", "Office Story",
      ])
  }
}
private func comicItem(id: String, libraryId: String, title: String, tags: [String] = [])
  -> ReadableItem
{
  ReadableItem(
    id: SourceType.KAVITA.remoteItemId(id), sourceType: .KAVITA, libraryId: libraryId, remoteId: id,
    title: title, format: .CBZ, kind: .COMIC,
    comicMetadata: ComicMetadata(series: title, tags: tags))
}
