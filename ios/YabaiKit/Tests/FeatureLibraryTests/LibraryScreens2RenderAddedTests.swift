import CoreModel
import Foundation
import ImageIO
import SwiftUI
import Testing
import UniformTypeIdentifiers
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryScreens2RenderAddedTests {
  @Test func added_filter_overview_render() async throws {
    let genres = ["Drama", "Mystery", "Adventure", "Historical", "Science fiction", "Nonfiction"]
    let pool = genres.map { name in
      ReadableItem(id: name, sourceType: .GRIMMORY, libraryId: "library", title: name,
                   format: .EPUB, bookMetadata: .init(genres: [name]))
    }
    let covers = LibraryFilterCovers(pool: pool, coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in })
    await covers.prepare()
    #expect(covers.books(.Genre, "mYSTERY").first?.id == "Mystery")
    #expect(covers.books(.Genre, "Missing").isEmpty)
    let counts = LibraryFilterFacetCounts(formats: [.EPUB: 4, .CBZ: 2],
                                          readingStatuses: [.NOT_STARTED: 6, .IN_PROGRESS: 4, .FINISHED: 2],
                                          genres: ["mystery": 3, "drama": 2])
    let state = LibraryFilterSheetState(panels: [.ReadingStatus, .Genre, .Format, .Author, .Pages],
      filters: .init(formats: [.EPUB], genres: ["Mystery"]),
      facets: .init(formats: [.EPUB, .CBZ], authors: ["Ruth Amari", "Lena Aster"], genres: genres,
                    counts: counts), shownCount: 3, totalCount: 12)
    let sheet = LibraryFilterSurface(state: state, covers: covers)
    try render55(VStack(spacing: 0) {
      AppPanelHeader(state.title, subtitle: state.subtitle, onClose: state.dismiss) { sheet.headerActions }
      AppSearchField(query: .constant(""), placeholder: "Genre, author, place or tag")
      LibraryFilterOverview(state: state, covers: covers).sections
      sheet.footer.padding(AppLayout.inset)
    }, "filters-overview", minHeight: 450)
  }
  @Test func added_facet_page_render() throws {
    let state = LibraryFilterSheetState(panels: [.Author], filters: .init(authors: ["Ruth Amari"]),
      facets: .init(authors: ["Ruth Amari", "Lena Aster", "Tomas Ellery"]), shownCount: 4, initialPanel: .Author)
    try render55(VStack(spacing: 0) {
      AppPanelHeader(state.title, onBack: state.back, onClose: state.dismiss)
      AppSearchField(query: .constant(""), placeholder: state.facetSearchPlaceholder)
      LibraryFacetList(state: state, covers: nil, panel: .Author, data: .init(groups: state.facetGroups, letters: [], lettered: false), searching: false).facetRows
    }, "facet-author", minHeight: 250)
  }
  @Test func added_exact_pages_return_does_not_add_inline_range_controls() throws {
    let state = LibraryFilterSheetState(panels: [.Pages], shownCount: 10)
    func overview() -> some View {
      VStack(spacing: 0) { LibraryFilterOverviewSection(panel: .Pages, state: state, covers: nil, hasChoice: true) }
        .frame(width: 393).appTheme(DesignTokens.graphite)
    }
    let before = try screenPixels(overview())
    state.push(.Pages); state.back()
    let after = try screenPixels(overview())
    #expect(screenPixelDifference(before, after) <= 1)
    #expect(state.page == nil)
  }
  @Test func added_sort_and_view_render() throws {
    let state = LibraryBrowseControlsState(sortMode: .LAST_READ, availableSortModes: [.LAST_READ, .TITLE, .ISSUE_COUNT], onCoverAsPrintedChanged: { _ in })
    try render55(VStack(spacing: 0) {
      AppPanelHeader("Sort and display", onClose: state.dismiss)
      LibraryBrowseOptionsContent(state: state)
        .environment(\.loopScaleJacket, AnyView(ResolvedLibraryCover(
          item: slice55Book(), coverImageUrlProvider: { _, _ in nil }, imageVariant: .ShelfRow, showReadBadge: false)))
    }, "sort-and-view", minHeight: 400)
  }
  @Test func added_search_screen_results_and_scope_header_render() async throws {
    let book = slice55Book(tags: ["Japan"])
    let state = LibrarySearchPanelState(query: "Book", source: .GRIMMORY, sourceItems: [book], results: [book])
    try await state.resolveSuggestions()
    try render55(VStack(spacing: 0) {
      AppSearchBar(query: .constant(state.query), placeholder: state.model.placeholder, focus: .constant(false), onCancel: {})
      LibrarySearchPanelResults(state: state, still: true)
    }, "search-results", minHeight: 200)
    let books = ["Low Tide", "Night Crossing", "Juniper", "A Summer Atlas", "Ochre", "The Salt Orchard"].map {
      ReadableItem(id: $0, sourceType: .GRIMMORY, libraryId: "library", title: $0, format: .EPUB,
                   bookMetadata: .init(author: "Mira Kalden"))
    }
    var progress: ModelStringMap<ItemProgressSummary> = [:]
    for (index, item) in books.enumerated() {
      progress[item.id] = .init(label: "33%", fraction: 0.33, lastReadAtEpochMillis: Int64(index + 1))
    }
    for query in ["absent", ""] {
      let panel = LibrarySearchPanelState(
        query: query, source: book.sourceType, sourceItems: books, results: query.isEmpty ? books : [],
        progress: progress)
      try await panel.resolveSuggestions()
      try render55(VStack(spacing: 0) {
        AppSearchBar(query: .constant(panel.query), placeholder: panel.model.placeholder, focus: .constant(false), onCancel: {})
        LibrarySearchPanelResults(state: panel, still: true)
      }, query.isEmpty ? "search" : "miss", minHeight: 120)
    }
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
  let content = view.frame(width: 393).appTheme(DesignTokens.graphite)
    .environment(\.loopSheet, true).background(DesignTokens.graphite.colors.background.color)
  let renderer = ImageRenderer(content: content)
  let image = try #require(renderer.cgImage)
  #expect(image.width == 393 && image.height >= minHeight)
  let a = try screenPixels(content); let b = try screenPixels(content)
  #expect(screenPixelDifference(a, b) <= 1)
  let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent(".build/slice55-renders")
  try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  #if os(macOS)
  // ImageRenderer draws placeholders for platform text fields and switches. Capture the mounted
  // controls for visual comparison while keeping the deterministic drawing checks above.
  let mount = ScreenTestMount(content)
  defer { mount.close() }
  mount.window.setContentSize(mount.host.fittingSize)
  _ = try mount.pixels()
  let bitmap = try #require(mount.host.bitmapImageRepForCachingDisplay(in: mount.host.bounds))
  mount.host.cacheDisplay(in: mount.host.bounds, to: bitmap)
  let capture = try #require(bitmap.cgImage)
  #else
  let capture = image
  #endif
  let destination = try #require(CGImageDestinationCreateWithURL(root.appendingPathComponent(name + ".png") as CFURL, UTType.png.identifier as CFString, 1, nil))
  CGImageDestinationAddImage(destination, capture, nil)
  #expect(CGImageDestinationFinalize(destination))
}
