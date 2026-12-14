import CoreModel
import Foundation
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryScreens2RenderAddedTests {
  @Test func added_filter_overview_render() throws {
    let state = LibraryFilterSheetState(panels: [.ReadingStatus, .Format, .Genre, .Author, .Pages],
      filters: .init(formats: [.EPUB], genres: ["Mystery"]),
      facets: .init(formats: [.EPUB, .CBZ], authors: ["Ruth Amari", "Lena Aster"], genres: ["Drama", "Mystery", "Adventure"]), shownCount: 72, totalCount: 1474)
    let sheet = LibraryFilterSheet(state: state)
    try render55(VStack(spacing: 0) {
      AppPanelHeader(state.title, subtitle: state.subtitle, onClose: state.dismiss) { sheet.headerActions }
      AppSearchField(query: .constant(""), placeholder: "Find a place, tag, mood or author")
      LibraryFilterOverview(state: state, covers: nil).sections
      sheet.footer.padding(AppLayout.inset)
    }, "filters-overview", minHeight: 450)
  }
  @Test func added_facet_page_render() throws {
    let state = LibraryFilterSheetState(panels: [.Author], filters: .init(authors: ["Ruth Amari"]),
      facets: .init(authors: ["Ruth Amari", "Lena Aster", "Tomas Ellery"]), shownCount: 4, initialPanel: .Author)
    try render55(VStack(spacing: 0) {
      AppPanelHeader(state.title, onBack: state.back, onClose: state.dismiss)
      AppSearchField(query: .constant(""), placeholder: state.facetSearchPlaceholder)
      LibraryFilterFacetPage(state: state).facetRows
    }, "facet-author", minHeight: 250)
  }
  @Test func added_exact_pages_return_does_not_add_inline_range_controls() throws {
    let state = LibraryFilterSheetState(panels: [.Pages], shownCount: 10)
    func overview() -> some View {
      VStack(spacing: 0) { LibraryFilterLengthSection(state: state) }
        .frame(width: 393).appTheme(DesignTokens.graphite)
    }
    let before = try screenPixels(overview())
    state.showExactPages(); state.back()
    let after = try screenPixels(overview())
    #expect(screenPixelDifference(before, after) <= 1)
    #expect(!state.showsExactPages)
  }
  @Test func added_sort_and_view_render() throws {
    let state = LibraryBrowseControlsState(sortMode: .LAST_READ, availableSortModes: [.LAST_READ, .TITLE, .ISSUE_COUNT], onCoverAsPrintedChanged: { _ in })
    try render55(VStack(spacing: 0) {
      AppPanelHeader("Sort and view", onClose: state.dismiss)
      LibraryBrowseOptionsContent(state: state)
    }, "sort-and-view", minHeight: 400)
  }
  @Test func added_search_screen_results_and_bottom_field_render() async throws {
    let book = slice55Book(tags: ["Japan"])
    let state = LibrarySearchPanelState(query: "Book", source: .GRIMMORY, sourceItems: [book], results: [book])
    try await state.resolveSuggestions()
    try render55(VStack(spacing: 0) {
      LibrarySearchPanelResults(state: state)
      AppSearchPanelFieldRow(query: .constant(state.query), placeholder: state.model.placeholder, autoFocus: false, onClose: {})
    }, "search-results", minHeight: 200)
  }
  @Test func added_applied_chips_row_render_and_empty_has_zero_height() throws {
    var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "render", items: [])
    input.filterPanels = [.Genre, .Format]; input.filters = .init(formats: [.EPUB], genres: ["Mystery"])
    let state = LibraryScreenState(input: input)
    try render55(LibraryAppliedFiltersRow(state: state).chips, "applied-chips", minHeight: 30)
    input.filters = .init()
    let empty = LibraryAppliedFiltersRow(state: .init(input: input)).fixedSize()
    // Native ScrollView is intentionally absent for the empty row.
    let size = ImageRenderer(content: empty).cgImage.map { CGSize(width: $0.width, height: $0.height) }
    #expect(size == nil || size?.height == 0)
  }
}
@MainActor private func render55<V: View>(_ view: V, _ name: String, minHeight: Int) throws {
  // ImageRenderer cannot rasterize native scroll containers: render their actual child views.
  let content = view.frame(width: 393).appTheme(DesignTokens.graphite).background(DesignTokens.graphite.colors[.surfaceContainer].color)
  let renderer = ImageRenderer(content: content)
  let image = try #require(renderer.cgImage)
  #expect(image.width == 393 && image.height >= minHeight)
  let a = try screenPixels(content); let b = try screenPixels(content)
  #expect(screenPixelDifference(a, b) <= 1)
  let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice55-renders")
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  let destination = try #require(CGImageDestinationCreateWithURL(root.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil))
  CGImageDestinationAddImage(destination, image, nil)
  #expect(CGImageDestinationFinalize(destination))
}
