#if os(macOS)
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibrarySearchRenderTests {
    private enum Scene: String, CaseIterable {
        case recent, results, noMatches, noBooks
    }

    private func catalog() -> [ReadableItem] {
        let titles = ["The Last Train to the Southern Coast", "Salt Orchard", "Winter Tide",
                      "The Ferryman", "Pale Gold", "Atlas of the Sea", "High Summer", "Skylight"]
        return titles.enumerated().map { index, title in
            var book = ReadableItem(id: String(index), sourceType: .GRIMMORY, libraryId: "1",
                title: title, format: .EPUB,
                bookMetadata: .init(authors: [index == 0 ? "Pip Hallow" : "Oona Fitch"],
                                    genres: index == 0 ? [] : ["Adventure"]))
            if index == 0 { book.description = "A coastal adventure starts with a missing letter." }
            return book
        }
    }

    @Test func threeSuggestionsKeepExactMatchFirstAndReplaceAnOldPool() async throws {
        let book = slice55Book(tags: ["Japan today", "Japan nights", "Japan coast", "Japan"])
        let state = LibrarySearchPanelState(query: "Japan", source: .GRIMMORY, sourceItems: [book], results: [])
        try await state.resolveSuggestions()
        #expect(state.suggestions.count == 3)
        #expect(state.suggestions.first?.chip.value == "Japan")
        #expect(state.sections == [.tags])
        await state.prepareCovers()
        let first = try #require(state.covers)
        let version = state.revision
        let chip = try #require(state.suggestions.first?.chip)
        let next = slice55Book("next", tags: ["Italy"])
        state.update(sourceItems: [next], results: [next], filters: .init(), panels: [], sorting: .init(),
                     progress: [:], localIDs: [])
        #expect(state.suggestions.isEmpty)
        state.choose(.FilterByTag(chip), forQuery: "Japan", suggestionVersion: version)
        #expect(!state.isClosing)
        await state.prepareCovers()
        #expect(first !== state.covers)
        #expect(state.covers?.books(.Tag, "Italy") == [next])
    }

    @Test func onlyVisibleGenresApplyFromCurrentOrderAndShelvesTakeNoSlots() async throws {
        let book = ReadableItem(id: "1", sourceType: .GRIMMORY, libraryId: "1", title: "Test", format: .EPUB,
            bookMetadata: .init(genres: ["Adventure", "Adventure two", "Adventure three"], shelves: ["Ad"]))
        var applied = LibraryFilterState()
        let panel = LibrarySearchPanelState(query: "Ad", source: .GRIMMORY, sourceItems: [book], results: [],
            panels: [.Genre], onFiltersChanged: { applied = $0 })
        try await panel.resolveSuggestions()
        #expect(panel.suggestions.count == 3 && panel.suggestions.allSatisfy { $0.chip.row == .GENRE })
        let chip = try #require(panel.suggestions.first?.chip)
        let version = panel.revision
        panel.update(sourceItems: [book], results: [], filters: .init(), panels: [.Format],
                     sorting: .init(tags: ["new": .init(kind: .ERA)]), progress: [:], localIDs: [])
        try await panel.resolveSuggestions()
        #expect(panel.suggestions.isEmpty)
        panel.update(sourceItems: [book], results: [], filters: .init(), panels: [.Genre],
                     sorting: .init(tags: ["new": .init(kind: .ERA)]), progress: [:], localIDs: [])
        try await panel.resolveSuggestions()
        #expect(panel.suggestions.count == 3)
        panel.choose(.FilterByTag(chip), forQuery: "Ad", suggestionVersion: version)
        #expect(!panel.isClosing)
        panel.choose(.FilterByTag(chip), forQuery: "Ad", suggestionVersion: panel.revision)
        panel.finishClosing()
        var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "genre", items: [book])
        input.filterPanels = [.Format]
        input.filters = applied
        let screen = LibraryScreenState(input: input)
        #expect(screen.appliedFilterCount == 1 && screen.appliedFilterValues.first?.label == chip.value)
    }

    @Test func visibleBookAndTagAskOnceWithoutFetchingTheWholeList() async throws {
        let tagBook = slice55Book("tag")
        let results = (0..<50).map { slice55Book(String($0), tags: []) }
        let pool = [tagBook] + results
        var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "test", items: [])
        input.filterPool = pool
        let library = LibraryScreenState(input: input)
        var requests: [String: Int] = [:]
        let request: LibraryCoverVisibleAction = { book, variant in
            #expect(variant == .Grid)
            requests[book.id, default: 0] += 1
        }
        library.coverURL = { _, _ in nil }
        library.onCoverVisible = request
        let panel = LibrarySearchPanelState(query: "Japan", source: .GRIMMORY, sourceItems: pool, results: results,
            coverURL: { _, _ in nil }, onCoverVisible: request, library: library)
        let mount = ScreenTestMount(LibrarySearchPanel(state: panel).frame(width: 375, height: 600))
        defer { mount.close() }
        try await mount.settle { requests["0"] != nil && requests["tag"] != nil }
        #expect(requests["tag"] == 1)
        let original = try #require(panel.covers)
        #expect(original === library.filterCovers)
        panel.setQuery("Japa")
        panel.update(sourceItems: pool, results: results, filters: .init(), panels: [.Tag], sorting: .init(),
                     progress: [:], localIDs: [])
        try await mount.settle { panel.suggestions.count == 1 }
        #expect(panel.covers === original)
        #expect(requests["0"] == 1)
        #expect(requests["49"] == nil)
        #expect(requests.count < results.count)
    }

    @Test func tagRowRequestsEachMissingJacketOnceOnRedraw() async throws {
        let pool = (0..<4).map { slice55Book(String($0)) }
        var requests: [String] = []
        let panel = LibrarySearchPanelState(query: "Japan", source: .GRIMMORY, sourceItems: pool, results: [],
            coverURL: { _, _ in nil }, onCoverVisible: { book, _ in requests.append(book.id) })
        try await panel.resolveSuggestions()
        await panel.prepareCovers()
        let content = LibrarySearchPanelResults(state: panel).frame(width: 375)
        let mount = ScreenTestMount(content)
        defer { mount.close() }
        try await mount.settle { requests.count >= 3 }
        mount.host.rootView = content
        mount.host.layoutSubtreeIfNeeded()
        await Task.yield()
        #expect(requests.sorted() == ["0", "1", "2"])
    }

    @ViewBuilder private func page(_ scene: Scene, _ panel: LibrarySearchPanelState) -> some View {
        if scene == .noBooks {
            LibraryEmptyState(source: .GRIMMORY, filtersActive: true)
                .padding(.horizontal, AppLayout.gutter)
        } else {
            LibrarySearchPanel(state: panel)
        }
    }

    @Test(arguments: [375, 402])
    func phonePages(width: Int) async throws {
        let books = catalog()
        var progress: ModelStringMap<ItemProgressSummary> = [:]
        for (index, fraction) in [Float(0.24), 0.71, 1, 0.002, 0.15, 0.99, 0.2, 0.33].enumerated() {
            progress[String(index)] = .init(label: "Resume from saved location", fraction: fraction,
                                           lastReadAtEpochMillis: Int64(10 - index))
        }
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent(".build/search-renders")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for theme in [DesignTokens.graphite, DesignTokens.paper] {
            for size in [DynamicTypeSize.large, .accessibility3] {
                for scene in Scene.allCases {
                    var visible = Set<String>()
                    let query = scene == .results ? "advent" : scene == .noMatches ? "xyzzy" : ""
                    let panel = LibrarySearchPanelState(query: query, source: .GRIMMORY, sourceItems: books,
                        results: scene == .noMatches ? [] : books, progress: progress,
                        coverURL: { _, _ in nil }, onCoverVisible: { item, _ in visible.insert(item.id) })
                    let content = page(scene, panel).frame(width: CGFloat(width), height: 812, alignment: .top)
                        .background(theme.colors.background.color)
                        .dynamicTypeSize(size).appTheme(theme)
                        .environment(\.phonePreviewScale, size.phoneBodyPoints / 17)
                    let mount = ScreenTestMount(content)
                    defer { mount.close() }
                    mount.window.setContentSize(.init(width: CGFloat(width), height: 812))
                    switch scene {
                    case .recent:
                        #expect(panel.shown.map(\.id) == ["0", "1", "2", "3", "4", "5"])
                        try await mount.settle { visible.contains("0") && (size.isAccessibilitySize || visible.count == 6) }
                    case .results:
                        try await mount.settle {
                            panel.sections == [.tags, .books, .showAll] &&
                            panel.covers?.books(.Genre, "Adventure").count == 3 && visible.isSuperset(of: ["0", "1", "2", "3"])
                        }
                        #expect(panel.showAllLabel == "Show all 8 in All books")
                    case .noMatches:
                        try await mount.settle { panel.focusRequested && panel.sections == [.noMatches] }
                        #expect(visible.isEmpty)
                    case .noBooks:
                        await Task.yield()
                    }
                    mount.host.layoutSubtreeIfNeeded()
                    let bounds = mount.host.bounds
                    #expect(bounds.width == CGFloat(width))
                    let bitmap = try #require(mount.host.bitmapImageRepForCachingDisplay(in: bounds))
                    mount.host.cacheDisplay(in: bounds, to: bitmap)
                    let png = try #require(bitmap.representation(using: .png, properties: [:]))
                    #expect(png.count > 5000)
                    try png.write(to: directory.appendingPathComponent("\(scene.rawValue)-\(theme.id)-\(width)-\(size).png"))
                }
            }
        }
    }
}
#endif
