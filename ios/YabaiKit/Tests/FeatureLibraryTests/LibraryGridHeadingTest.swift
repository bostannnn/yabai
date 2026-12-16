import CoreModel
import Testing

@testable import FeatureLibrary

struct LibraryGridHeadingTest {
  @Test("catalog kind is books, comics, or both") func kinds() {
    #expect(libraryCatalogKind(items: [item("a", .EPUB), item("b", .PDF)]) == .Books)
    #expect(libraryCatalogKind(items: [item("a", .CBZ)]) == .Comics)
    #expect(libraryCatalogKind(items: [item("a", .EPUB), item("b", .CBR)]) == .Mixed)
    #expect(libraryCatalogKind(items: []) == .Books)
  }
  @Test("the whole catalog reads All books with its count") func whole() {
    #expect(
      heading(.Books, shown: 180, total: 1474)
        == LibraryGridHeading(title: "All books", count: "1,474"))
    #expect(heading(.Mixed, shown: 3, total: 3).title == "All titles")
  }
  @Test("filters name the kind and count against the whole") func filtered() {
    #expect(
      heading(.Comics, filters: true, shown: 304, total: 1474)
        == LibraryGridHeading(title: "Comics", count: "304 of 1,474"))
    #expect(heading(.Books, filters: true, shown: 12, total: 12).count == "12")
  }
  @Test("a search reads Results") func search() {
    #expect(
      heading(.Books, search: true, shown: 2, total: 1474)
        == LibraryGridHeading(title: "Results", count: "2"))
  }
  @Test("no count until the catalog has loaded") func loading() {
    #expect(
      heading(.Comics, shown: nil, total: nil)
        == LibraryGridHeading(title: "All comics", count: nil))
  }
  @Test("An empty catalog avoids guessing the kind but preserves empty search counts") func empty() {
    #expect(heading(.Books, shown: 0, total: 0) == LibraryGridHeading(title: "All titles", count: nil))
    #expect(heading(.Books, search: true, shown: 0, total: 0).count == "0")
    #expect(heading(.Comics, filters: true, shown: 0, total: 3).count == "0 of 3")
  }
  private func heading(
    _ kind: LibraryCatalogKind, search: Bool = false, filters: Bool = false, shown: Int?,
    total: Int?
  ) -> LibraryGridHeading {
    libraryGridHeading(
      kind: kind, searchActive: search, filtersActive: filters, shownCount: shown,
      totalCount: total, locale: libraryTestLocale)
  }
  private func item(_ id: String, _ format: FormatType) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .LOCAL, libraryId: "local", title: "Item \(id)", format: format)
  }
}
