import CoreModel
import Testing
@testable import FeatureLibrary

struct LibraryPanelSearchTests {
  @Test func panelKeepsQuickSearchOrderAndReplacesChangedCatalog() async throws {
    let panel = LibraryPanelSearch()
    let original = LibraryDerivedStateComputer()
    let books = ["Other", "Café Noir", "CAFÉ", "Decafé", "Night"].map {
      ReadableItem(id: $0, sourceType: .GRIMMORY, libraryId: "lib", title: $0, format: .EPUB,
        bookMetadata: .init(author: $0 == "Night" ? "Café" : nil, tags: $0 == "Other" ? ["Café", "Japan"] : []))
    }
    var input = LibraryDerivedStateInput(selectedSource: .GRIMMORY, libraries: [], items: books)
    for query in ["", "  ", "cafe\u{301}", "CAFÉ", "cafe", "ca   no", "Japan", "absent"] {
      input.selectedLibrarySearchQuery = query
      let found = try await panel.compute(input)
      let old = try original.computeQuick(input)
      #expect(found.sourceItems == old.sourceItems)
      #expect(found.visibleItems == (nonblank(query) == nil ? [] : old.visibleItems))
    }
    input.items[0].title = "Absent"
    #expect(try await panel.compute(input).visibleItems.map(\.id) == ["Other"])
    input.selectedSource = .KAVITA
    input.selectedSeriesKeys = [.KAVITA: "lib::Road"]
    input.items = ["10", "2"].map {
      ReadableItem(id: $0, sourceType: .KAVITA, libraryId: "lib", title: "Issue \($0)", format: .CBZ,
        comicMetadata: .init(series: "Road", issueNumber: $0))
    }
    input.selectedLibrarySearchQuery = "road"
    let issues = try await panel.compute(input).visibleItems
    #expect(issues == (try original.computeQuick(input).visibleItems))
    #expect(issues.map(\.id) == ["2", "10"])
    #expect(await panel.indexBuilds == 3)
  }
}
